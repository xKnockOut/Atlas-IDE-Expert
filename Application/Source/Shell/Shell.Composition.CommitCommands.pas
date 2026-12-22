/// <summary>Befehle des Plugins rund um den Commit (#2587).</summary>
/// <remarks>
/// Internals-Rolle Shell: verbindet atlas.server.commitMessage (Lsp.CommitMessage) mit dem Vorschlag des Hosts
/// (TCoreCommitMessage) und den Einstellungen vcs.* zur Datei der Anfrage. Nebenläufig: git bzw. svn läuft im
/// Arbeitsthread, der Editor wartet nicht.</remarks>
unit Shell.Composition.CommitCommands;

interface

uses
  Atlas.Common.Configuration.Contract,
  Lsp.Commands,
  Shell.Composition.Settings;

type
  /// <summary>Meldet die Befehle rund um den Commit an.</summary>
  TShellCommitCommands = class
  public
    /// <summary>Meldet die Befehle an ACommands an; ASettings liefert die Einstellungen zur Datei der Anfrage und
    /// muss so lange bestehen wie ACommands.</summary>
    class procedure Attach(ACommands: TLspCommands; ASettings: TShellSettings); static;
    /// <summary>Commit-Nachricht zur Arbeitskopie der Datei (oder des Ordners) AFileName mit der ersten Zeile
    /// ATitle. False mit dem Grund in AError ohne Arbeitskopie oder wenn git bzw. svn scheitert.</summary>
    class function Suggest(const ASettings: TServerSettings; const AFileName, ATitle: string;
      out AText, AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Core.CommitMessage,
  Core.VersionControlChanges,
  Lsp.CommitMessage,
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

{ TShellCommitCommands }

class procedure TShellCommitCommands.Attach(ACommands: TLspCommands; ASettings: TShellSettings);
var
  mSource: TLspCommitMessageSource;
begin
  mSource :=
    function(const AFileName, ATitle: string; out AText, AError: string): Boolean
    begin
      Result := Suggest(ASettings.SettingsFor(AFileName), AFileName, ATitle, AText, AError);
    end;
  ACommands.RegisterConcurrent(TLspCommitMessage.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TLspCommitMessage.Execute(AArguments, mSource);
    end);
end;

class function TShellCommitCommands.Suggest(const ASettings: TServerSettings; const AFileName, ATitle: string;
  out AText, AError: string): Boolean;
begin
  AText := '';
  AError := '';
  try
    AText := TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess, ASettings, FolderOf(AFileName), ATitle);
    Result := True;
  except
    on E: EVcsChanges do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

end.
