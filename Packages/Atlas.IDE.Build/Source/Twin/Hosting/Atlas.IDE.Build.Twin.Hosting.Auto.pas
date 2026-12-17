/// <summary>Auslöser des Bau-Zwillings ohne VCL, Open Tools API und Prozesse.</summary>
/// <remarks>
/// Auslöser des Bau-Zwillings (#2303, build.twin.trigger), ohne VCL, Open Tools API und Prozesse: Die Shell fragt im
/// Takt Poll mit dem Stand der IDE, Poll sagt, ob der Zwilling jetzt (neu) bauen soll.
/// - manual: nie; nur der Befehl „Bau-Zwilling starten“.
/// - commit: wenn sich der Stand der Arbeitskopie (Marke aus .git bzw. .svn: Commit, Pull, Wechsel des Branchs)
///   geändert hat. Ohne Arbeitskopie (Marke leer) nie.
/// - idle: wenn seit dem letzten Lauf gespeichert oder committet wurde und die letzte Eingabe mindestens die
///   Ruhezeit zurückliegt.
/// Der erste Takt merkt sich nur den Stand: Der Start der IDE baut nicht. Läuft in der eigenen IDE ein Build oder der
/// Debugger, wartet der Auslöser (der Stand gilt dann als noch nicht gebaut). Jeder Stand löst höchstens einmal aus;
/// läuft beim nächsten Auslösen noch ein Lauf, bricht der Dienst ihn ab und beginnt neu (TAtlasTwinService.Retrigger).
/// </remarks>
unit Atlas.IDE.Build.Twin.Hosting.Auto;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTwinTrigger = (Manual, Commit, Idle);

  /// <summary>Stand der IDE bei einem Takt.</summary>
  TAtlasTwinAutoState = record
    /// <summary>Marke der Arbeitskopie (ändert sich mit Commit, Pull, Branch); '' ohne Arbeitskopie.</summary>
    Marker: string;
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
    FKey: string;
    FKnown: Boolean;
    /// <summary>Schlüssel des Stands AState: Marke der Arbeitskopie, bei idle mit Zahl der Speichervorgänge.</summary>
    function KeyOf(const AState: TAtlasTwinAutoState): string;
  public
    /// <summary>AQuietMs: Ruhezeit für idle.</summary>
    constructor Create(ATrigger: TAtlasTwinTrigger; AQuietMs: Cardinal);
    /// <summary>True: jetzt bauen (bzw. den laufenden Bau neu beginnen); der Stand gilt dann als gebaut.</summary>
    function Poll(const AState: TAtlasTwinAutoState): Boolean;
    /// <summary>manual, commit oder idle (ohne Groß-/Kleinschreibung); sonst manual.</summary>
    class function ParseTrigger(const AText: string): TAtlasTwinTrigger; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Exchange;

const
  cKeySeparator = '|';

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

function TAtlasTwinAuto.KeyOf(const AState: TAtlasTwinAutoState): string;
begin
  Result := AState.Marker;
  // Speichern zählt nur für idle; commit sieht allein die Marke der Arbeitskopie.
  if FTrigger = TAtlasTwinTrigger.Idle then
  begin
    Result := Result + cKeySeparator + IntToStr(AState.Saves);
  end;
end;

function TAtlasTwinAuto.Poll(const AState: TAtlasTwinAutoState): Boolean;
var
  mKey: string;
begin
  Result := False;
  if FTrigger = TAtlasTwinTrigger.Manual then
  begin
    Exit;
  end;
  mKey := KeyOf(AState);
  if not FKnown then
  begin
    FKnown := True;
    FKey := mKey;
    Exit;
  end;
  if (mKey = FKey) or AState.Busy then
  begin
    Exit;
  end;
  if (FTrigger = TAtlasTwinTrigger.Idle) and (AState.IdleMs < FQuietMs) then
  begin
    Exit;
  end;
  FKey := mKey;
  Result := True;
end;

end.
