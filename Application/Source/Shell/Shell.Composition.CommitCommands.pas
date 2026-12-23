/// <summary>Befehle des Plugins rund um den Commit (#2587).</summary>
/// <remarks>
/// Internals-Rolle Shell: verbindet atlas.server.commitMessage (Lsp.CommitMessage) mit dem Vorschlag des Hosts
/// (TCoreCommitMessage) und atlas.server.commitSplit (Core.CommitSplit.Protocol, #2589) mit dem Laden der Änderungen,
/// beide mit den Einstellungen vcs.* zur Datei der Anfrage. Nebenläufig: git bzw. svn läuft im
/// Arbeitsthread, der Editor wartet nicht.</remarks>
unit Shell.Composition.CommitCommands;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Core.CommitSplit.Source,
  Lsp.Commands,
  Lsp.CommitMessage,
  Shell.Composition.Settings;

type
  /// <summary>Meldet die Befehle rund um den Commit an.</summary>
  TShellCommitCommands = class
  public
    /// <summary>Meldet die Befehle an ACommands an; ASettings liefert die Einstellungen zur Datei der Anfrage und
    /// muss so lange bestehen wie ACommands. ALogger nennt Dateien, die im Vorschlag fehlen.</summary>
    class procedure Attach(ACommands: TLspCommands; ASettings: TShellSettings; const ALogger: ILogger); static;
    /// <summary>Commit-Nachricht zur Arbeitskopie der Datei (oder des Ordners) AFileName mit der ersten Zeile
    /// ATitle. False mit dem Grund in ASuggestion ohne Arbeitskopie oder wenn git bzw. svn fehlt oder scheitert.
    /// ALogger nennt Dateien, die sich nicht lesen ließen.</summary>
    class function Suggest(const ASettings: TServerSettings; const AFileName, ATitle: string;
      out ASuggestion: TLspCommitSuggestion; const ALogger: ILogger = nil): Boolean; static;
    /// <summary>Änderungen der Arbeitskopie zu AFileName für die Aufteilung in Commits (#2589). False mit dem Grund
    /// in AError ohne Arbeitskopie, bei Konflikten oder wenn git bzw. svn fehlt oder scheitert.</summary>
    class function LoadSplit(const ASettings: TServerSettings; const AFileName: string;
      out AState: TCommitSplitState; out AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract,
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

/// <summary>Vorschlag mit den Einstellungen aus ASettings. Eigene Funktion: Fängt eine anonyme Methode in Attach eine
/// andere derselben Routine ein, hält sich der gemeinsame Rahmen fest und wird nie frei.</summary>
function SourceOf(ASettings: TShellSettings; const ALogger: ILogger): TLspCommitMessageSource;
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  Result :=
    function(const AFileName, ATitle: string; out ASuggestion: TLspCommitSuggestion): Boolean
    var
      mRoot: string;
    begin
      Result := TShellCommitCommands.Suggest(ASettings.ProjectSettingsOf(AFileName, mRoot), AFileName, ATitle,
        ASuggestion, mLogger);
    end;
end;

/// <summary>Laden für die Aufteilung mit den Einstellungen aus ASettings.</summary>
function SplitLoadOf(ASettings: TShellSettings): TCommitSplitLoad;
begin
  Result :=
    function(const AFileName: string; out AState: TCommitSplitState; out AError: string): Boolean
    var
      mRoot: string;
    begin
      Result := TShellCommitCommands.LoadSplit(ASettings.ProjectSettingsOf(AFileName, mRoot), AFileName, AState,
        AError);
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
  mSource: TLspCommitMessageSource;
  mSplit: ICommitSplitProtocol;
begin
  mSplit := TCommitSplitProtocol.Create(SplitLoadOf(ASettings));
  AttachSplit(ACommands, mSplit);
  mSource := SourceOf(ASettings, ALogger);
  ACommands.RegisterConcurrent(TLspCommitMessage.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TLspCommitMessage.Execute(AArguments, mSource);
    end);
end;

class function TShellCommitCommands.Suggest(const ASettings: TServerSettings; const AFileName, ATitle: string;
  out ASuggestion: TLspCommitSuggestion; const ALogger: ILogger): Boolean;
begin
  ASuggestion := Default(TLspCommitSuggestion);
  try
    ASuggestion.Text := TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess, ASettings, FolderOf(AFileName),
      ATitle, ASuggestion.Files, ALogger);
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
  out AState: TCommitSplitState; out AError: string): Boolean;
begin
  AState := Default(TCommitSplitState);
  AError := '';
  try
    // Vor dem Abbruch der Anfrage aufhören: Danach käme beim Plugin kein Grund mehr an.
    AState := TCoreCommitMessage.LoadSplit(TShellPlatformAdapters.VcsAccess, ASettings, FolderOf(AFileName),
      ASettings.RequestTimeoutMs div 5 * 4);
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
