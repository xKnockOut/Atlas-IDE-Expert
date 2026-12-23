/// <summary>Änderungen der Versionsverwaltung in einem eigenen Thread ermitteln (#2585).</summary>
/// <remarks>
/// Host-Rolle Core, hinter Core.ChangesCheck.Run. git und svn brauchen in einer großen Arbeitskopie oder auf einem
/// Netzlaufwerk länger als eine Scheibe, und der Befehl läuft in der Reihenfolge der Nachrichten: Ohne eigenen Thread
/// stünden bis dahin alle Anfragen des Editors. Der Aufrufer wartet mit WaitFor höchstens so lange, wie er will, und
/// holt das Ergebnis mit Take. Wer das Objekt freigibt, bevor es fertig ist, beendet git und wartet nur noch auf dessen
/// Ende. Das Ergebnis liest später selbst noch Texte über denselben Zugriff; sein Abbruch gehört deshalb nicht diesem
/// Objekt.</remarks>
unit Core.ChangesCheck.Load;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.PendingRequests,
  Core.VersionControlChanges;

type
  /// <summary>Neuer Zugriff auf git und svn, der endet, sobald ACancelled True liefert.</summary>
  TChangesCheckVcs = reference to function(const ACancelled: TFunc<Boolean>): TCoreVcsAccess;

  /// <summary>Ein Lauf von git bzw. svn im Hintergrund.</summary>
  TChangesCheckLoad = class
  private
    FAccess: TCoreVcsAccess;
    FSettings: TServerSettings;
    FFolder: string;
    FWithLines: Boolean;
    /// <summary>Abgebrochen, sobald niemand mehr das Ergebnis will. Der Zugriff hält es mit fest und fragt es noch,
    /// wenn dieses Objekt schon weg ist.</summary>
    FStop: IJsonRpcCancellationSource;
    /// <summary>Hat der Aufrufer das Ergebnis geholt?</summary>
    FTaken: Boolean;
    /// <summary>Gesetzt, sobald der Thread nichts mehr tut; erst danach liest der Aufrufer das Ergebnis.</summary>
    FEnded: TEvent;
    FThread: TThread;
    FChanges: TVcsChanges;
    FFailed: Boolean;
    FReason: TVcsFailure;
    FError: string;
    /// <summary>Ermittelt die Änderungen; im Thread.</summary>
    procedure Load;
    /// <summary>Hält das Ergebnis oder den Fehler von Load fest; im Thread.</summary>
    procedure Execute;
  public
    /// <summary>Beginnt sofort: Änderungen der Arbeitskopie um AFolder gegenüber dem letzten Stand, neue Dateien
    /// eingeschlossen, mit AWithLines auch die geänderten Zeilen. ASettings: vcs.*.</summary>
    constructor Create(const AVcs: TChangesCheckVcs; const ASettings: TServerSettings; const AFolder: string;
      AWithLines: Boolean);
    /// <summary>Beendet git, wenn es noch läuft, und wartet auf den Thread.</summary>
    destructor Destroy; override;
    /// <summary>Wartet höchstens AMs Millisekunden; True, sobald das Ergebnis da ist.</summary>
    function WaitFor(AMs: Cardinal): Boolean;
    /// <summary>Das Ergebnis, nur nach WaitFor = True und einmal; es gehört dem Aufrufer. EVcsChanges ohne Arbeitskopie
    /// oder wenn git bzw. svn scheitert.</summary>
    function Take: TVcsChanges;
  end;

implementation

/// <summary>Frage nach dem Abbruch von AStop, die für sich allein gültig bleibt.</summary>
function QuestionOf(const AStop: IJsonRpcCancellationSource): TFunc<Boolean>;
var
  mStop: IJsonRpcCancellationSource;
begin
  mStop := AStop;
  Result :=
    function: Boolean
    begin
      Result := mStop.IsCancellationRequested;
    end;
end;

{ TChangesCheckLoad }

constructor TChangesCheckLoad.Create(const AVcs: TChangesCheckVcs; const ASettings: TServerSettings;
  const AFolder: string; AWithLines: Boolean);
begin
  inherited Create;
  FStop := TJsonRpcCancellation.Create;
  FAccess := AVcs(QuestionOf(FStop));
  FSettings := ASettings;
  FFolder := AFolder;
  FWithLines := AWithLines;
  FEnded := TEvent.Create(nil, True, False, '');
  FThread := TThread.CreateAnonymousThread(Execute);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

destructor TChangesCheckLoad.Destroy;
begin
  if FThread <> nil then
  begin
    if not FTaken then
    begin
      FStop.Cancel;
      // svn läuft über den Prozess, git fragt selbst nach dem Abbruch.
      FAccess.Process.Cancel;
    end;
    FThread.WaitFor;
    FThread.Free;
  end;
  FEnded.Free;
  FChanges.Free;
  inherited Destroy;
end;

procedure TChangesCheckLoad.Load;
begin
  FChanges := TVcsChanges.Detect(FAccess, FFolder, FSettings.VcsProvider, FSettings.VcsGitPath, FSettings.VcsSvnPath,
    FSettings.VcsTimeoutSeconds);
  // SVN liest die Änderungen aus svn status (Vorgabebasis), Git vergleicht mit HEAD samt Index und neuen Dateien.
  FChanges.Load(FChanges.WorkingRef, False, not FChanges.HasMergeBase, True, FWithLines);
end;

procedure TChangesCheckLoad.Execute;
begin
  try
    Load;
  except
    on E: Exception do
    begin
      FFailed := True;
      FReason := TVcsFailure.Failed;
      FError := E.Message;
      if E is EVcsChanges then
      begin
        FReason := EVcsChanges(E).Reason;
      end;
    end;
  end;
  FEnded.SetEvent;
end;

function TChangesCheckLoad.WaitFor(AMs: Cardinal): Boolean;
begin
  Result := FEnded.WaitFor(AMs) = TWaitResult.wrSignaled;
end;

function TChangesCheckLoad.Take: TVcsChanges;
begin
  if FFailed then
  begin
    raise EVcsChanges.CreateFor(FReason, FError);
  end;
  Result := FChanges;
  FChanges := nil;
  FTaken := True;
end;

end.
