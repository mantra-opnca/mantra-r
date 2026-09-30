use extendr_api::prelude::*;
use mantra_api::{data, engine, fit, information, model};
use std::fs;

fn parse_model(path: &str) -> extendr_api::Result<model::ModelPackage> {
    let bytes = fs::read(path).map_err(|error| Error::Other(error.to_string()))?;
    model::load_model_package(&bytes)
        .map(|loaded| loaded.package)
        .map_err(|error| Error::Other(error.to_string()))
}

fn parse_events(path: &str) -> extendr_api::Result<data::SegmentedPopulation> {
    let bytes = fs::read(path).map_err(|error| Error::Other(error.to_string()))?;
    let loaded =
        data::load_event_document(&bytes).map_err(|error| Error::Other(error.to_string()))?;
    data::compile_events(&loaded.document.records).map_err(|error| Error::Other(error.to_string()))
}

fn json<T: serde::Serialize>(value: &T) -> extendr_api::Result<String> {
    serde_json::to_string(value).map_err(|error| Error::Other(error.to_string()))
}

fn read_json<T: serde::de::DeserializeOwned>(path: &str) -> extendr_api::Result<T> {
    let bytes = fs::read(path).map_err(|error| Error::Other(error.to_string()))?;
    serde_json::from_slice(&bytes).map_err(|error| Error::Other(error.to_string()))
}

#[extendr]
fn rust_inspect_model(model_path: &str) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    json(&serde_json::json!({
        "schema_version": package.schema_version,
        "scientific_model": package.scientific_model.id,
        "semantic_hash": package.semantic_hash().map_err(|error| Error::Other(error.to_string()))?,
        "capability_requirements": package.capability_requirements,
    }))
}

#[extendr]
fn rust_simulate(model_path: &str, events_path: &str) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    let plan = package
        .compile()
        .map_err(|error| Error::Other(error.to_string()))?;
    let population = parse_events(events_path)?;
    let mut rows = Vec::new();
    for subject in &population.subjects {
        rows.extend(
            engine::simulate_subject(&plan, subject, &vec![0.0; plan.eta_dimension()], model::GenericOdeSolverPolicy::default())
                .map_err(|error| Error::Other(error.to_string()))?,
        );
    }
    json(&rows)
}

#[extendr]
fn rust_evaluate_population(model_path: &str, events_path: &str) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    let plan = package
        .compile()
        .map_err(|error| Error::Other(error.to_string()))?;
    let population = parse_events(events_path)?;
    let result = engine::evaluate_population(&plan, &population, &model::RuntimePolicy::default())
        .map_err(|error| Error::Other(error.to_string()))?;
    json(&result)
}

#[extendr]
fn rust_information(model_path: &str, events_path: &str) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    let plan = package
        .compile()
        .map_err(|error| Error::Other(error.to_string()))?;
    let population = parse_events(events_path)?;
    let result = information::expected_fim_eta_zero(&plan, &population, 1e-5, model::GenericOdeSolverPolicy::default())
        .map_err(|error| Error::Other(error.to_string()))?;
    json(&result)
}

#[extendr]
fn rust_uncertainty(
    model_path: &str,
    events_path: &str,
    fit_result_path: &str,
    request_path: &str,
) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    let population = parse_events(events_path)?;
    let fitted: fit::FitResult = read_json(fit_result_path)?;
    let request: fit::ParameterUncertaintyRequest = read_json(request_path)?;
    let result = fit::estimate_parameter_uncertainty(
        &package,
        &fitted,
        &population,
        &model::RuntimePolicy::default(),
        &request,
    )
    .map_err(|error| Error::Other(error.to_string()))?;
    json(&result)
}

#[extendr]
fn rust_sir(
    model_path: &str,
    events_path: &str,
    fit_result_path: &str,
    request_path: &str,
) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    let population = parse_events(events_path)?;
    let fitted: fit::FitResult = read_json(fit_result_path)?;
    let request: fit::SirRequest = if request_path.is_empty() {
        fit::SirRequest::default()
    } else {
        read_json(request_path)?
    };
    let result = fit::estimate_sir_uncertainty(
        &package,
        &fitted,
        &population,
        &model::RuntimePolicy::default(),
        &request,
    )
    .map_err(|error| Error::Other(error.to_string()))?;
    json(&result)
}

#[extendr]
fn rust_simulate_uncertainty(
    model_path: &str,
    events_path: &str,
    uncertainty_report_path: &str,
    simulation_config_path: &str,
    allow_unqualified: bool,
) -> extendr_api::Result<String> {
    let package = parse_model(model_path)?;
    let population = parse_events(events_path)?;
    let uncertainty: fit::ParameterUncertaintyReport = read_json(uncertainty_report_path)?;
    let simulation: engine::SimulationConfig = read_json(simulation_config_path)?;
    let result = fit::simulate_population_with_uncertainty_report(
        &package,
        &population,
        &model::RuntimePolicy::default(),
        &fit::UncertaintySimulationConfig {
            simulation,
            allow_unqualified_parameter_uncertainty: allow_unqualified,
        },
        &uncertainty,
    )
    .map_err(|error| Error::Other(error.to_string()))?;
    json(&result)
}

extendr_module! {
    mod mantra;
    fn rust_inspect_model;
    fn rust_simulate;
    fn rust_evaluate_population;
    fn rust_information;
    fn rust_uncertainty;
    fn rust_sir;
    fn rust_simulate_uncertainty;
}
