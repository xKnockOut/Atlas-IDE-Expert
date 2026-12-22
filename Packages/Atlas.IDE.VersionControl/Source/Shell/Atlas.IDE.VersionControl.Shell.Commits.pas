/// <summary>Verbindet die Commit-Nachricht (#2587) mit Server, Tracker und IDE.</summary>
/// <remarks>
/// Fragt den laufenden Server nebenläufig zu anderen Befehlen; die Antwort kommt nur bei offenem Scope des Moduls. Nur
/// die Komposition ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Commits;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Teil des Moduls rund um Commits: starten, anhalten und Einstellungen.</summary>
  TAtlasVcsShellCommits = class
  public
    /// <summary>Startet mit dem Dienst AVcs; Antworten des Servers nur, solange AScope offen ist.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Hält den Teil an.</summary>
    class procedure Stop; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow,
  Atlas.IDE.VersionControl.Shell.CommitMessageServices;

const
  /// <summary>Befehl für den Vorschlag der Commit-Nachricht.</summary>
  cMessageCommand = 'atlas.server.commitMessage';
  /// <summary>Zeitlimit des Befehls; der Server liest alle geänderten Dateien in beiden Fassungen.</summary>
  cServerMs = 60000;

/// <summary>Anfrage der Commit-Nachricht, nebenläufig an den laufenden Server; False, wenn er nicht läuft.</summary>
function MessageAsk(const AScope: IAtlasModuleScope): TAtlasCommitMessageAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(mScope,
        TAtlasFeature.CommitMessage, cMessageCommand, AArguments, cServerMs, ADone);
    end;
end;

{ TAtlasVcsShellCommits }

class procedure TAtlasVcsShellCommits.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  TAtlasIdeCommitMessage.Install(TAtlasCommitMessageParts.Services(AVcs, MessageAsk(AScope)));
end;

class procedure TAtlasVcsShellCommits.Stop;
begin
  TAtlasIdeCommitMessage.Uninstall;
end;

class procedure TAtlasVcsShellCommits.ApplySettings;
begin
  TAtlasIdeCommitMessage.ApplySettings;
end;

end.
