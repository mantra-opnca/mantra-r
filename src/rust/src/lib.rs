//! The R bridge to the `mantra` command line (issue #43). Every R function runs the CLI's own
//! parser and command arms in process through `mantra_cli::run_args`, so a result, a report file
//! and a run bundle are the ones the `mantra` binary writes for the same arguments. Nothing here
//! reimplements a command.
//!
//! Live status (issue #76): the command runs on a worker thread while R's own thread receives its
//! `mantra.progress-event/v1alpha1` lines and hands each to an R function, so R is only ever
//! called from the thread it runs on, and the status is drawn while the command works.

use extendr_api::prelude::*;
use mantra_api::bundle::{BundleEnvironment, BundleFrontend};
use std::sync::mpsc::{self, RecvTimeoutError, SyncSender};
use std::sync::Mutex;
use std::time::Duration;

/// Status lines a slow R callback lets queue before the CLI drops the next ones.
const PROGRESS_QUEUE: usize = 64;
/// How often R's thread looks for a finished command when no status arrives.
const POLL: Duration = Duration::from_millis(50);

/// Collects what the CLI would print, for the R wrapper to return and to raise as warnings.
struct Session {
    args: Vec<String>,
    frontend: BundleFrontend,
    stdout: Mutex<Vec<String>>,
    warnings: Mutex<Vec<String>>,
    progress: Option<SyncSender<String>>,
}

impl mantra_cli::Frontend for Session {
    fn stdout(&self, text: &str) {
        self.stdout.lock().unwrap().push(text.to_string());
    }

    fn warning(&self, message: &str) {
        self.warnings.lock().unwrap().push(message.to_string());
    }

    fn environment(&self) -> BundleEnvironment {
        let mut environment = BundleEnvironment::capture(self.args.clone());
        environment.frontend = Some(self.frontend.clone());
        environment
    }

    fn progress_host(&self) -> Option<SyncSender<String>> {
        self.progress.clone()
    }
}

fn panic_message(panic: &(dyn std::any::Any + Send)) -> String {
    format!(
        "mantra panicked: {}",
        panic
            .downcast_ref::<String>()
            .map(String::as_str)
            .or_else(|| panic.downcast_ref::<&str>().copied())
            .unwrap_or("unknown panic")
    )
}

/// Runs `args` (`mantra` first) and returns, as JSON, the exit status, what was printed and the
/// warnings, and the error message when the command failed. Never raises: the R wrapper raises
/// the warnings before the error, as the CLI prints them before it exits. `progress`, when it is
/// an R function, receives each status line of a run that asked for status (`--progress on`).
#[extendr]
fn rust_run(args: Vec<String>, version: &str, call: &str, progress: Robj) -> String {
    let callback = Function::try_from(progress).ok();
    let (sender, receiver) = mpsc::sync_channel(PROGRESS_QUEUE);
    let session = Session {
        args: args.clone(),
        frontend: BundleFrontend {
            name: "mantra-r".to_string(),
            version: version.to_string(),
            call: call.to_string(),
        },
        stdout: Mutex::new(Vec::new()),
        warnings: Mutex::new(Vec::new()),
        progress: callback.is_some().then_some(sender),
    };
    let outcome = std::thread::scope(|scope| {
        // The command's own thread: as deep a stack as the execution layer gives its workers.
        let worker = std::thread::Builder::new()
            .name("mantra-command".into())
            .stack_size(mantra_api::exec::WORKER_STACK_BYTES)
            .spawn_scoped(scope, || {
                std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                    mantra_cli::run_args(args, &session)
                }))
            })
            .expect("spawn the command thread");
        let mut callback = callback;
        let mut deliver = |line: String| {
            if let Some(function) = &callback {
                // A callback that fails stops receiving; the command goes on.
                if function.call(pairlist!(line)).is_err() {
                    callback = None;
                }
            }
        };
        loop {
            match receiver.recv_timeout(POLL) {
                Ok(line) => deliver(line),
                Err(RecvTimeoutError::Timeout) if worker.is_finished() => break,
                Err(RecvTimeoutError::Timeout) => {}
                Err(RecvTimeoutError::Disconnected) => break,
            }
        }
        let outcome = worker.join();
        while let Ok(line) = receiver.try_recv() {
            deliver(line);
        }
        outcome
    });
    let (status, error) = match outcome {
        Ok(Ok(Ok(mantra_cli::Exit::Success))) => ("success", None),
        Ok(Ok(Ok(mantra_cli::Exit::Failure))) => ("failure", None),
        Ok(Ok(Err(error))) => ("error", Some(format!("{error:#}"))),
        Ok(Err(panic)) | Err(panic) => ("error", Some(panic_message(panic.as_ref()))),
    };
    serde_json::json!({
        "status": status,
        "stdout": session.stdout.into_inner().unwrap(),
        "warnings": session.warnings.into_inner().unwrap(),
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
