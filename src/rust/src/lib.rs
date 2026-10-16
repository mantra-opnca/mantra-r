//! The R bridge to the `mantra` command line (issue #43). Every R function runs the CLI's own
//! parser and command arms in process through `mantra_cli::run_args`, so a result, a report file
//! and a run bundle are the ones the `mantra` binary writes for the same arguments. Nothing here
//! reimplements a command.

use extendr_api::prelude::*;
use mantra_api::bundle::{BundleEnvironment, BundleFrontend};
use std::cell::RefCell;

/// Collects what the CLI would print, for the R wrapper to return and to raise as warnings.
struct Session {
    args: Vec<String>,
    frontend: BundleFrontend,
    stdout: RefCell<Vec<String>>,
    warnings: RefCell<Vec<String>>,
}

impl mantra_cli::Frontend for Session {
    fn stdout(&self, text: &str) {
        self.stdout.borrow_mut().push(text.to_string());
    }

    fn warning(&self, message: &str) {
        self.warnings.borrow_mut().push(message.to_string());
    }

    fn environment(&self) -> BundleEnvironment {
        let mut environment = BundleEnvironment::capture(self.args.clone());
        environment.frontend = Some(self.frontend.clone());
        environment
    }
}

/// Runs `args` (`mantra` first) and returns, as JSON, the exit status, what was printed and the
/// warnings, and the error message when the command failed. Never raises: the R wrapper raises
/// the warnings before the error, as the CLI prints them before it exits.
#[extendr]
fn rust_run(args: Vec<String>, version: &str, call: &str) -> String {
    let session = Session {
        args: args.clone(),
        frontend: BundleFrontend {
            name: "mantra-r".to_string(),
            version: version.to_string(),
            call: call.to_string(),
        },
        stdout: RefCell::new(Vec::new()),
        warnings: RefCell::new(Vec::new()),
    };
    let outcome = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        mantra_cli::run_args(args, &session)
    }));
    let (status, error) = match outcome {
        Ok(Ok(mantra_cli::Exit::Success)) => ("success", None),
        Ok(Ok(mantra_cli::Exit::Failure)) => ("failure", None),
        Ok(Err(error)) => ("error", Some(format!("{error:#}"))),
        Err(panic) => (
            "error",
            Some(format!(
                "mantra panicked: {}",
                panic
                    .downcast_ref::<String>()
                    .map(String::as_str)
                    .or_else(|| panic.downcast_ref::<&str>().copied())
                    .unwrap_or("unknown panic")
            )),
        ),
    };
    serde_json::json!({
        "status": status,
        "stdout": session.stdout.into_inner(),
        "warnings": session.warnings.into_inner(),
        "error": error,
    })
    .to_string()
}

/// The CLI's subcommands and flags, read from its parser (`mantra_cli::command_spec`).
#[extendr]
fn rust_command_spec() -> String {
    mantra_cli::command_spec().to_string()
}

extendr_module! {
    mod mantra;
    fn rust_run;
    fn rust_command_spec;
}
