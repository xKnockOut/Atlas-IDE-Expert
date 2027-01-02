/// <summary>Auslöser des Bau-Zwillings ohne VCL, Open Tools API und Prozesse.</summary>
/// <remarks>
/// Auslöser des Bau-Zwillings (#2303, build.twin.trigger), ohne VCL, Open Tools API und Prozesse:
/// Atlas.IDE.Build.Twin.Providers.Triggers fragt im Takt Poll mit dem Stand der IDE, Poll sagt, ob der
/// Zwilling jetzt (neu) bauen soll.
/// - manual: nie; nur der Befehl „Bau-Zwilling starten“.
/// - commit: wenn sich Branch oder Revision der Arbeitskopie geändert hat (Commit, Pull, Wechsel des Branchs). Ohne
///   Arbeitskopie (Marke leer) nie.
/// - idle: wenn seit dem letzten Lauf gespeichert oder committet wurde und die letzte Eingabe mindestens die
///   Ruhezeit zurückliegt.
/// Die Marke aus .git bzw. .svn ist nur der billige Vorfilter: Auch git gc oder svn cleanup ändern sie. Eine neue Marke
/// zählt erst, wenn die Versionsverwaltung dazu geantwortet hat (Atlas.IDE.Build.Twin.Internals.Revision) und die
/// Antwort vom gebauten Stand abweicht. Antwortet sie nicht oder ist die Antwort zum gebauten Stand unbekannt,
/// entscheidet die Marke allein: lieber ein Bau zu viel als ein Auslöser, der still liegen bleibt.
/// Der erste Takt und jeder Takt mit einem anderen Projektordner merken sich nur den Stand: Der Start der IDE und das
/// Öffnen, Wechseln oder Schließen eines Projekts bauen nicht. Läuft in der eigenen IDE ein Build oder der Debugger,
/// wartet der Auslöser (der Stand gilt dann als noch nicht gebaut). Jeder Stand löst höchstens einmal aus; auch ein
/// Start von Hand merkt ihn (BeginByHand), nimmt ihn aber zurück, wenn der Lauf nicht bis zum Bau kommt (Revoke,
/// #4353). Läuft beim nächsten Auslösen noch ein Lauf, bricht der Dienst ihn ab und beginnt neu
/// (IAtlasTwinFlow.Retrigger).
/// </remarks>
unit Atlas.IDE.Build.Twin.Internals.Auto;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTwinTrigger = (Manual, Commit, Idle);

  /// <summary>Stand der IDE bei einem Takt.</summary>
  TAtlasTwinAutoState = record
    /// <summary>Ordner des Projekts, das der Zwilling baute; '' ohne geöffnetes Projekt.</summary>
    Folder: string;
    /// <summary>Marke der Arbeitskopie; ändert sie sich, kann sich der Stand geändert haben. '' ohne Arbeitskopie.
    /// </summary>
    Marker: string;
    /// <summary>Marke, zu der Revision die Antwort ist; '' = noch keine Antwort.</summary>
    AnsweredMarker: string;
    /// <summary>Branch und Revision zu AnsweredMarker; '' = die Versionsverwaltung antwortete nicht.</summary>
    Revision: string;
    /// <summary>Zahl der Speichervorgänge seit dem Laden des Moduls.</summary>
    Saves: Integer;
    /// <summary>Millisekunden seit der letzten Eingabe.</summary>
    IdleMs: Cardinal;
    /// <summary>In der eigenen IDE läuft ein Build oder der Debugger.</summary>
    Busy: Boolean;
  end;

  TAtlasTwinAuto = class
  private
    FTrigger: TAtlasTwinTrigger;
    FQuietMs: Cardinal;
    /// <summary>Projektordner des gemerkten Stands; '' = noch keiner oder ohne Projekt.</summary>
    FFolder: string;
    /// <summary>Marke der Arbeitskopie im gemerkten Stand.</summary>
    FMarker: string;
    /// <summary>Branch und Revision im gemerkten Stand; '' = unbekannt.</summary>
    FRevision: string;
    /// <summary>Speichervorgänge im gemerkten Stand.</summary>
    FSaves: Integer;
    /// <summary>Gemerkter Stand vor einem Start von Hand, den Revoke wiederherstellt.</summary>
    FBefore: TAtlasTwinAutoState;
    /// <summary>Gilt FBefore?</summary>
    FHasBefore: Boolean;
    /// <summary>Übernimmt die Antwort zum gemerkten Stand; dieselbe Antwort zu einer neuen Marke heißt, dass AState
    /// noch der gemerkte Stand ist.</summary>
    procedure TakeAnswer(const AState: TAtlasTwinAutoState);
    /// <summary>Weicht AState im selben Projektordner so vom gemerkten Stand ab, dass der Auslöser bauen soll?
    /// </summary>
    function IsNew(const AState: TAtlasTwinAutoState): Boolean;
  public
    /// <summary>AQuietMs: Ruhezeit für idle.</summary>
    constructor Create(ATrigger: TAtlasTwinTrigger; AQuietMs: Cardinal);
    /// <summary>True: jetzt bauen (bzw. den laufenden Bau neu beginnen); der Stand gilt dann als gebaut.</summary>
    function Poll(const AState: TAtlasTwinAutoState): Boolean;
    /// <summary>Merkt AState als gebaut: Er löst nicht mehr aus.</summary>
    procedure Remember(const AState: TAtlasTwinAutoState);
    /// <summary>Ein Start von Hand baut AState: wie Remember, bis Revoke ihn zurücknimmt.</summary>
    procedure BeginByHand(const AState: TAtlasTwinAutoState);
    /// <summary>Der Start von Hand kam nicht bis zum Bau: Es gilt wieder der Stand davor. Wirkungslos, wenn seitdem ein
    /// anderer Stand gemerkt wurde.</summary>
    procedure Revoke;
    /// <summary>manual, commit oder idle (ohne Groß-/Kleinschreibung); sonst manual.</summary>
    class function ParseTrigger(const AText: string): TAtlasTwinTrigger; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Settings.Exchange;

{ TAtlasTwinAuto }

constructor TAtlasTwinAuto.Create(ATrigger: TAtlasTwinTrigger; AQuietMs: Cardinal);
begin
  inherited Create;
  FTrigger := ATrigger;
  FQuietMs := AQuietMs;
end;

class function TAtlasTwinAuto.ParseTrigger(const AText: string): TAtlasTwinTrigger;
var
  mTrigger: TAtlasTwinTrigger;
begin
  for mTrigger := Low(TAtlasTwinTrigger) to High(TAtlasTwinTrigger) do
  begin
    if SameText(Trim(AText), cBuildTwinTriggerNames[Ord(mTrigger)]) then
    begin
      Exit(mTrigger);
    end;
  end;
  Result := TAtlasTwinTrigger.Manual;
end;

procedure TAtlasTwinAuto.TakeAnswer(const AState: TAtlasTwinAutoState);
begin
  if (AState.AnsweredMarker <> AState.Marker) or (AState.Revision = '') then
  begin
    Exit;
  end;
  if AState.Marker = FMarker then
  begin
    FRevision := AState.Revision;
  end
  else if AState.Revision = FRevision then
  begin
    FMarker := AState.Marker;
  end;
end;

function TAtlasTwinAuto.IsNew(const AState: TAtlasTwinAutoState): Boolean;
begin
  // Eine leere Marke ist kein Stand: Es gibt keine Arbeitskopie, oder ihre Verwaltungsdaten waren gerade nicht lesbar.
  // Ohne Antwort zur neuen Marke wartet der Auslöser auf den nächsten Takt.
  Result := (AState.Marker <> '') and (AState.Marker <> FMarker) and (AState.AnsweredMarker = AState.Marker);
  // Speichern zählt nur für idle; commit sieht allein die Arbeitskopie.
  if FTrigger = TAtlasTwinTrigger.Idle then
  begin
    Result := Result or (AState.Saves <> FSaves);
  end;
end;

procedure TAtlasTwinAuto.BeginByHand(const AState: TAtlasTwinAutoState);
var
  mBefore: TAtlasTwinAutoState;
begin
  mBefore := Default(TAtlasTwinAutoState);
  mBefore.Folder := FFolder;
  mBefore.Marker := FMarker;
  mBefore.AnsweredMarker := FMarker;
  mBefore.Revision := FRevision;
  mBefore.Saves := FSaves;
  Remember(AState);
  FBefore := mBefore;
  FHasBefore := True;
end;

procedure TAtlasTwinAuto.Revoke;
begin
  if FHasBefore then
  begin
    Remember(FBefore);
  end;
end;

procedure TAtlasTwinAuto.Remember(const AState: TAtlasTwinAutoState);
begin
  FHasBefore := False;
  FFolder := AState.Folder;
  FMarker := AState.Marker;
  FRevision := '';
  FSaves := AState.Saves;
  TakeAnswer(AState);
end;

function TAtlasTwinAuto.Poll(const AState: TAtlasTwinAutoState): Boolean;
begin
  Result := False;
  if (AState.Folder = '') or not TPathKeys.Same(AState.Folder, FFolder) then
  begin
    // Erster Takt, Projekt geöffnet, gewechselt oder geschlossen: nichts davon ist eine Änderung am Projekt.
    Remember(AState);
    Exit;
  end;
  TakeAnswer(AState);
  if (FTrigger = TAtlasTwinTrigger.Manual) or AState.Busy or not IsNew(AState) then
  begin
    Exit;
  end;
  if (FTrigger = TAtlasTwinTrigger.Idle) and (AState.IdleMs < FQuietMs) then
  begin
    Exit;
  end;
  Remember(AState);
  Result := True;
end;

end.
