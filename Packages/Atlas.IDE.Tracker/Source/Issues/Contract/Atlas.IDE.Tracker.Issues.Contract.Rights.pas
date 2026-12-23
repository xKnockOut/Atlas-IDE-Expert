/// <summary>Vertrag für die Rechte des Benutzers im Issue-Tracker: Arten, Stand einer Verbindung, Leser und
/// Auskunft.</summary>
/// <remarks>
/// Rechte des angemeldeten Benutzers je Tracker-Projekt (#2437), damit Knöpfe und Felder ohne Recht gleich gesperrt
/// sind, statt erst beim Schreiben mit 403 zu scheitern.
/// - Die Anbieter lesen sie (IAtlasTrackerRightsReader, abgefragt mit Supports): YouTrack aus dem Hub, GitHub aus den
///   permissions des Repositorys.
/// - Die Oberfläche fragt nur IAtlasTrackerRights: ohne Netz, im Hauptthread, aus dem Zwischenspeicher.
/// - Unbekannt (Abfrage läuft noch oder scheitert, älterer Server, fremdes Projekt) heißt erlaubt; der Tracker
///   entscheidet dann beim Schreiben wie bisher.
/// Workflow-Regeln lassen sich daraus nicht vorhersagen; Ablehnungen bleiben möglich.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Rights;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Recht im Projekt des Trackers.</summary>
  TAtlasTrackerRight = (
    /// <summary>Issue anlegen.</summary>
    CreateIssue,
    /// <summary>Issue bearbeiten: Zustand, Zuständigkeit, Felder, Beschreibung (GitHub: Zuweisen, Schließen).
    /// </summary>
    UpdateIssue,
    /// <summary>Private Felder bearbeiten (YouTrack); GitHub wie UpdateIssue.</summary>
    UpdatePrivate,
    /// <summary>Kommentar schreiben.</summary>
    Comment,
    /// <summary>Issues verknüpfen, auch Unteraufgaben.</summary>
    LinkIssue,
    /// <summary>Zeit buchen.</summary>
    LogTime,
    /// <summary>Dateien anhängen.</summary>
    Attach,
    /// <summary>Projekt bearbeiten: Versionen bzw. Meilensteine.</summary>
    UpdateProject,
    /// <summary>Tags setzen und entfernen (#3803), bei GitHub Labels, dort auch am eigenen Issue nur mit Triage.
    /// YouTrack nennt es nie: Dort hängt es am einzelnen Tag, nicht am Projekt.</summary>
    SetTag);

  /// <summary>Auskunft zu einem Recht.</summary>
  TAtlasTrackerRightState = (
    /// <summary>Nicht bekannt: gilt als erlaubt.</summary>
    Unknown,
    /// <summary>Vorhanden.</summary>
    Granted,
    /// <summary>Nur an Issues, die der Benutzer selbst angelegt hat.</summary>
    OwnOnly,
    /// <summary>Fehlt.</summary>
    Denied);
{$SCOPEDENUMS OFF}

  /// <summary>Menge von Rechten.</summary>
  TAtlasTrackerRightSet = set of TAtlasTrackerRight;

  /// <summary>Wo ein Recht gilt.</summary>
  TAtlasTrackerGrant = record
    /// <summary>In allen Projekten.</summary>
    Everywhere: Boolean;
    /// <summary>Das Recht gilt noch an Stellen, die Atlas keinem Projekt zuordnen kann: Wo es nicht genannt ist, gilt
    /// es als unbekannt statt als fehlend.</summary>
    Unclear: Boolean;
    /// <summary>Projekte wie in TAtlasTrackerTarget.Project ("ATL" bzw. "owner/repo").</summary>
    Projects: TArray<string>;
    /// <summary>Gilt das Recht in AProject (ohne Groß-/Kleinschreibung)?</summary>
    function Covers(const AProject: string): Boolean;
  end;

  /// <summary>Gelesene Rechte einer Verbindung.</summary>
  TAtlasTrackerRights = record
    /// <summary>Rechte, zu denen der Tracker etwas sagt; alle anderen sind unbekannt. Leer = nichts bekannt.
    /// </summary>
    Reported: TAtlasTrackerRightSet;
    /// <summary>Rechte, die an eigenen Issues auch ohne Freigabe gelten, sofern der Benutzer Issues anlegen darf.
    /// </summary>
    OnOwnIssues: TAtlasTrackerRightSet;
    /// <summary>Anmeldename des Benutzers für OnOwnIssues; '' = unbekannt.</summary>
    Me: string;
    /// <summary>Projekte, für die die Antwort vollständig ist; in anderen gilt ein fehlendes Recht als unbekannt.
    /// </summary>
    Projects: TArray<string>;
    /// <summary>Wo die Rechte gelten.</summary>
    Grants: array[TAtlasTrackerRight] of TAtlasTrackerGrant;
    /// <summary>Nichts bekannt: alles erlaubt.</summary>
    class function Unknown: TAtlasTrackerRights; static;
    /// <summary>Auskunft zu ARight in AProject ("ATL" bzw. "owner/repo").</summary>
    function StateOf(const AProject: string; ARight: TAtlasTrackerRight): TAtlasTrackerRightState;
    /// <summary>Hängt eine Auskunft davon ab, wem das Issue gehört? Nur dann braucht es Me.</summary>
    function NeedsMe: Boolean;
  end;

  /// <summary>Wofür ein Recht gefragt ist: Verbindung, Issue bzw. Projekt und wer das Issue angelegt hat.</summary>
  TAtlasTrackerRightAsk = record
    /// <summary>Verbindung.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Kennung des Issues ("ATL-12", "#753") oder Projekt ("ATL"); '' = Projekt aus Target.</summary>
    Key: string;
    /// <summary>Anmeldename dessen, der das Issue angelegt hat; '' = unbekannt.</summary>
    Author: string;
    /// <summary>Frage zum Issue AKey bei ATarget, angelegt von AAuthor ('' = unbekannt).</summary>
    class function ForIssue(const ATarget: TAtlasTrackerTarget; const AKey, AAuthor: string): TAtlasTrackerRightAsk;
      static;
    /// <summary>Frage zum Projekt AProject bei ATarget; '' = Projekt aus ATarget.</summary>
    class function ForProject(const ATarget: TAtlasTrackerTarget; const AProject: string): TAtlasTrackerRightAsk;
      static;
    /// <summary>Projekt der Frage: bei GitHub das Repository aus Target, sonst der Teil von Key vor der Nummer, ohne
    /// Key das Projekt aus Target.</summary>
    function Project: string;
  end;

  /// <summary>Rechte lesen; Anbieter, die das können, setzen es zusätzlich um. Im Hintergrund.</summary>
  IAtlasTrackerRightsReader = interface
    ['{5E0C9A47-1D83-4B6F-A2C5-94E7B8D3F160}']
    /// <summary>Kennung, unter der die Rechte von ATarget gemerkt werden: je Server bzw. bei GitHub je Repository; ''
    /// ohne Server.</summary>
    function RightsId(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Rechte des angemeldeten Benutzers, insgesamt höchstens ACall.TimeoutMs. False mit AError, wenn sie
    /// nicht lesbar sind (dann gilt alles als erlaubt).</summary>
    function ReadRights(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Auskunft über Rechte aus dem Zwischenspeicher, ohne Netz; nur im Hauptthread. Fehlt der Stand einer
  /// Verbindung oder ist er alt, holt die erste Frage ihn im Hintergrund nach.</summary>
  IAtlasTrackerRights = interface
    ['{B7429D1E-6F35-4C08-8E9A-2D51C3A7F084}']
    /// <summary>Darf der Benutzer ARight an AAsk? True auch, solange es nicht bekannt ist.</summary>
    function Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
    /// <summary>Tooltip, warum ARight an AAsk gesperrt ist („Kein Recht ‚Issue bearbeiten‘ in ATL“); '' = erlaubt.
    /// </summary>
    function Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <summary>Rechte von ATarget neu lesen („Aktualisieren“); bis dahin gilt der bisherige Stand.</summary>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
  end;

implementation

uses
  System.SysUtils;

/// <summary>Enthält ANames AName (ohne Groß-/Kleinschreibung)?</summary>
function HasName(const ANames: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  for mName in ANames do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasTrackerGrant }

function TAtlasTrackerGrant.Covers(const AProject: string): Boolean;
begin
  Result := Everywhere or HasName(Projects, AProject);
end;

{ TAtlasTrackerRights }

class function TAtlasTrackerRights.Unknown: TAtlasTrackerRights;
begin
  Result := Default(TAtlasTrackerRights);
end;

function TAtlasTrackerRights.StateOf(const AProject: string; ARight: TAtlasTrackerRight): TAtlasTrackerRightState;
begin
  if not (ARight in Reported) then
  begin
    Exit(TAtlasTrackerRightState.Unknown);
  end;
  if Grants[ARight].Covers(AProject) then
  begin
    Exit(TAtlasTrackerRightState.Granted);
  end;
  Result := TAtlasTrackerRightState.Denied;
  if Grants[ARight].Unclear or not HasName(Projects, AProject) then
  begin
    Result := TAtlasTrackerRightState.Unknown;
  end
  else if (ARight in OnOwnIssues) and (StateOf(AProject, TAtlasTrackerRight.CreateIssue) <>
    TAtlasTrackerRightState.Denied) then
  begin
    Result := TAtlasTrackerRightState.OwnOnly;
  end;
end;

function TAtlasTrackerRights.NeedsMe: Boolean;
var
  mProject: string;
  mRight: TAtlasTrackerRight;
begin
  Result := False;
  for mRight in OnOwnIssues do
  begin
    for mProject in Projects do
    begin
      if StateOf(mProject, mRight) = TAtlasTrackerRightState.OwnOnly then
      begin
        Exit(True);
      end;
    end;
  end;
end;

{ TAtlasTrackerRightAsk }

class function TAtlasTrackerRightAsk.ForIssue(const ATarget: TAtlasTrackerTarget; const AKey,
  AAuthor: string): TAtlasTrackerRightAsk;
begin
  Result.Target := ATarget;
  Result.Key := Trim(AKey);
  Result.Author := Trim(AAuthor);
end;

class function TAtlasTrackerRightAsk.ForProject(const ATarget: TAtlasTrackerTarget;
  const AProject: string): TAtlasTrackerRightAsk;
begin
  Result := ForIssue(ATarget, AProject, '');
end;

function TAtlasTrackerRightAsk.Project: string;
var
  mDash, mNumber: Integer;
begin
  Result := Target.Project;
  // GitHub: Kennungen ("#753") nennen kein Projekt, das Repository steht im Ziel.
  if (Key = '') or SameText(Target.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Exit;
  end;
  Result := Key;
  mDash := Key.LastIndexOf('-');
  if (mDash > 0) and TryStrToInt(Key.Substring(mDash + 1), mNumber) then
  begin
    Result := Key.Substring(0, mDash);
  end;
end;

end.
