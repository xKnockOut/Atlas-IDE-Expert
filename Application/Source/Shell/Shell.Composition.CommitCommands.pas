/// <summary>Befehle des Plugins rund um den Commit (#2587).</summary>
/// <remarks>
/// Internals-Rolle Shell: verbindet atlas.server.commitMessage (Lsp.CommitMessage) mit dem Vorschlag des Hosts
/// (TCoreCommitMessage) und atlas.server.commitSplit (Core.CommitSplit.Protocol, #2589) mit dem Laden der Änderungen,
/// beide mit den Einstellungen vcs.* zur Datei der Anfrage. Nebenläufig und als Auftrag (Core.CommitJobs): git bzw. svn
/// läuft in einem eigenen Thread, der Editor wartet nicht, und die Anfrage endet vor requestTimeoutMs.</remarks>
unit Shell.Composition.CommitCommands;

interface

uses
  Atlas.Common.CommitMessage.Progress,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Core.CommitSplit.Source,
  Lsp.Adapters.Commands,
  Lsp.CommitMessage,
  Shell.Composition.Settings;

type
  /// <summary>Meldet die Befehle rund um den Commit an.</summary>
  TShellCommitCommands = class
  public
    /// <summary>Meldet die Befehle an ACommands an; ASettings liefert die Einstellungen zur Datei der Anfrage und
    /// muss so lange bestehen wie ACommands. ALogger nennt Dateien, die im Vorschlag fehlen.</summary>
    class procedure Attach(ACommands: TLspCommands; ASettings: TShellSettings; const ALogger: ILogger); static;
    /// <summary>Commit-Nachricht zur Arbeitskopie zu ARequest. False mit dem Grund in ASuggestion ohne Arbeitskopie
    /// oder wenn git bzw. svn fehlt oder scheitert. AStep (nil erlaubt) hört den Fortschritt, ALogger nennt Dateien,
    /// die sich nicht lesen ließen.</summary>
    class function Suggest(const ASettings: TServerSettings; const ARequest: TLspCommitRequest;
      const AStep: TCommitStep; out ASuggestion: TLspCommitSuggestion; const ALogger: ILogger = nil): Boolean; static;
    /// <summary>Änderungen der Arbeitskopie zu AFileName für die Aufteilung in Commits (#2589). False mit dem Grund
    /// in AError ohne Arbeitskopie, bei Konflikten oder wenn git bzw. svn fehlt oder scheitert. AStep wie bei Suggest.
    /// </summary>
    class function LoadSplit(const ASettings: TServerSettings; const AFileName: string; const AStep: TCommitStep;
      out AState: TCommitSplitState; out AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Core.CommitJobs,
  Core.CommitMessage,
  Core.CommitSplit.Protocol,
  Core.VersionControlChanges,
  Shell.Composition.Platform;

/// <summary>Ordner, in dem git bzw. svn zu AFileName läuft: der Ordner selbst oder der der Datei.</summary>
function FolderOf(const AFileName: string): string;
begin
  Result := AFileName;
  if not TDirectory.Exists(AFileName) then
  begin
    Result := ExtractFileDir(AFileName);
  end;
end;

/// <summary>Vorschlag mit den Einstellungen aus ASettings. Je Methodenreferenz eine eigene Funktion: Fängt eine anonyme
/// Methode eine andere derselben Routine ein, hält sich der gemeinsame Rahmen fest und wird nie frei.</summary>
function SourceOf(ASettings: TShellSettings; const ALogger: ILogger): TLspCommitMessageSource;
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  Result :=
    function(const ARequest: TLspCommitRequest; const AStep: TCommitStep;
      out ASuggestion: TLspCommitSuggestion): Boolean
    var
      mRoot: string;
    begin
      Result := TShellCommitCommands.Suggest(ASettings.ProjectSettingsOf(ARequest.FileName, mRoot), ARequest, AStep,
        ASuggestion, mLogger);
    end;
end;

/// <summary>Rechnung der Commit-Nachricht zu ARequest für den Auftrag.</summary>
function MessageWorkOf(const ARequest: TLspCommitRequest; const ASource: TLspCommitMessageSource): TCommitJobWork;
var
  mRequest: TLspCommitRequest;
  mSource: TLspCommitMessageSource;
begin
  mRequest := ARequest;
  mSource := ASource;
  Result :=
    function(const AStep: TCommitStep): TJSONObject
    begin
      Result := TLspCommitMessage.Answer(mRequest, mSource, AStep);
    end;
end;

/// <summary>Macht aus dem Argument von atlas.server.commitMessage die Rechnung mit ASource.</summary>
function MessageStartOf(const ASource: TLspCommitMessageSource): TCommitJobStart;
var
  mSource: TLspCommitMessageSource;
begin
  mSource := ASource;
  Result :=
    function(AArgument: TJSONObject): TCommitJobWork
    begin
      Result := MessageWorkOf(TLspCommitMessage.RequestOf(AArgument), mSource);
    end;
end;

/// <summary>Meldet atlas.server.commitMessage an ACommands an; die Anmeldung hält AJobs.</summary>
procedure AttachMessage(ACommands: TLspCommands; const AJobs: ICommitJobs; const AStart: TCommitJobStart);
var
  mJobs: ICommitJobs;
  mStart: TCommitJobStart;
begin
  mJobs := AJobs;
  mStart := AStart;
  ACommands.RegisterConcurrent(TLspCommitMessage.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mJobs.Execute(AArguments, mStart);
    end);
end;

/// <summary>Laden für die Aufteilung mit den Einstellungen aus ASettings.</summary>
function SplitLoadOf(ASettings: TShellSettings): TCommitSplitLoad;
begin
  Result :=
    function(const AFileName: string; const AStep: TCommitStep; out AState: TCommitSplitState;
      out AError: string): Boolean
    var
      mRoot: string;
    begin
      Result := TShellCommitCommands.LoadSplit(ASettings.ProjectSettingsOf(AFileName, mRoot), AFileName, AStep,
        AState, AError);
    end;
end;

/// <summary>Meldet atlas.server.commitSplit an ACommands an; die Anmeldung hält AProtocol.</summary>
procedure AttachSplit(ACommands: TLspCommands; const AProtocol: ICommitSplitProtocol);
var
  mProtocol: ICommitSplitProtocol;
begin
  mProtocol := AProtocol;
  ACommands.RegisterConcurrent(TCommitSplitProtocol.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mProtocol.Execute(AArguments);
    end);
end;

{ TShellCommitCommands }

class procedure TShellCommitCommands.Attach(ACommands: TLspCommands; ASettings: TShellSettings;
  const ALogger: ILogger);
var
  mJobs: ICommitJobs;
  mSplit: ICommitSplitProtocol;
begin
  mSplit := TCommitSplitProtocol.Create(SplitLoadOf(ASettings));
  AttachSplit(ACommands, mSplit);
  mJobs := TCommitJobs.Create;
  AttachMessage(ACommands, mJobs, MessageStartOf(SourceOf(ASettings, ALogger)));
end;

class function TShellCommitCommands.Suggest(const ASettings: TServerSettings; const ARequest: TLspCommitRequest;
  const AStep: TCommitStep; out ASuggestion: TLspCommitSuggestion; const ALogger: ILogger): Boolean;
begin
  ASuggestion := Default(TLspCommitSuggestion);
  try
    ASuggestion.Text := TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess, ASettings,
      FolderOf(ARequest.FileName), ARequest.Title, ASuggestion.Files, ALogger, AStep);
    Result := True;
  except
    on E: EVcsChanges do
    begin
      ASuggestion.Error := E.Message;
      Result := False;
    end;
    // git bzw. svn lässt sich nicht starten.
    on E: ECompilerError do
    begin
      ASuggestion.Error := E.Message;
      Result := False;
    end;
  end;
end;

class function TShellCommitCommands.LoadSplit(const ASettings: TServerSettings; const AFileName: string;
  const AStep: TCommitStep; out AState: TCommitSplitState; out AError: string): Boolean;
begin
  AState := Default(TCommitSplitState);
  AError := '';
  try
    AState := TCoreCommitMessage.LoadSplit(TShellPlatformAdapters.VcsAccess, ASettings, FolderOf(AFileName), AStep);
    Result := True;
  except
    on E: EVcsChanges do
    begin
      AError := E.Message;
      Result := False;
    end;
    // git bzw. svn lässt sich nicht starten.
    on E: ECompilerError do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

end.
