unit Rules.Builtin.Concurrency.Threads;

// Nebenläufigkeitsregeln zur Lebensdauer von Threads und Tasks (Teil von Rules.Builtin.Concurrency,
// dort registriert): thread-use-after-free-on-terminate, thread-free-with-free-on-terminate,
// synchronize-in-destructor, thread-resume-suspend, thread-loop-without-terminated, anonymous-thread-not-started,
// task-exception-unobserved.

interface

uses
  System.SysUtils;

implementation

uses
  System.JSON,
  Atlas.Common.Localization.Texts,
  Rules.Builtin.Concurrency.Threads.Shared;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Concurrency.Threads', cTexts);

end.
