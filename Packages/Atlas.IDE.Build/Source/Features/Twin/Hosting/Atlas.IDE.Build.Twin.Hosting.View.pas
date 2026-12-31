/// <summary>Was das Fenster „Bau-Zwilling“ zeigt: Tönung, Filter, Auswahl, Fortschritt und Höhen.</summary>
/// <remarks>
/// Auswahl des Fensters „Bau-Zwilling“ (#2303) ohne VCL: Tönung einer Zeile, Filter „Nur Auffälliges“ und Suche, welche
/// Zeile nach einem Lauf zuerst zu sehen ist, Meldungen ohne Info, Fortschritt in Prozent und die Höhe der Meldungen
/// unter der Liste. Die Texte stehen in Atlas.IDE.Build.Twin.Hosting.Format.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.View;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Tönung: gewöhnlich, sauber, Warnung, Fehler, tritt zurück, läuft gerade.</summary>
  TAtlasTwinTone = (Plain, Good, Warn, Bad, Muted, Active);
  {$SCOPEDENUMS OFF}

  /// <summary>Auswahl und Aufteilung des Fensters „Bau-Zwilling“.</summary>
  TAtlasTwinView = class
  public const
    /// <summary>Mindesthöhe der Projektliste in Pixeln bei 96 dpi.</summary>
    cListMinimum = 100;
    /// <summary>Mindesthöhe der Meldungen in Pixeln bei 96 dpi.</summary>
    cMessagesMinimum = 60;
  public
    /// <summary>Tönung des Ergebnisses einer Zeile.</summary>
    class function Tone(const ARow: TAtlasMatrixRow): TAtlasTwinTone; static;
    /// <summary>Tönung der Art einer Meldung.</summary>
    class function MessageTone(const AMessage: TAtlasCompilerMessage): TAtlasTwinTone; static;
    /// <summary>Nummern der Zeilen, die zu sehen sind: mit AOnlyNotable nur, was Meldungen hat, fehlt oder gerade
    /// läuft; ASearch (ohne Groß-/Kleinschreibung) steht in Projekt, Ziel oder einer Meldung.</summary>
    class function Shown(const ARows: TArray<TAtlasMatrixRow>; AOnlyNotable: Boolean; const ASearch: string):
      TArray<Integer>; static;
    /// <summary>Erste Zeile mit Fehlern oder ohne Ergebnis, sonst die erste; -1 ohne Zeilen.</summary>
    class function FirstBad(const ARows: TArray<TAtlasMatrixRow>): Integer; static;
    /// <summary>Zeile mit Projekt, Ziel und Art von ARow; -1 ohne.</summary>
    class function IndexOf(const ARows: TArray<TAtlasMatrixRow>; const ARow: TAtlasMatrixRow): Integer; static;
    /// <summary>Meldungen einer Zeile ohne Info.</summary>
    class function Messages(const ARow: TAtlasMatrixRow): TArray<TAtlasCompilerMessage>; static;
    /// <summary>Fortschritt des Laufs in Prozent, nach Projekten; ohne deren Zahl nach Zielen.</summary>
    class function Percent(const AState: TAtlasTwinRunState): Integer; static;
    /// <summary>Höhe der Meldungen, wenn sich Liste und Meldungen ASpace teilen und AWanted gewünscht ist: Zuerst geben
    /// die Meldungen nach, aber nie unter ihre Mindesthöhe.</summary>
    class function MessagesHeight(ASpace, AWanted: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Build.Framework.Projects.Names;

/// <summary>Passt die Zeile zum Filter „Nur Auffälliges“?</summary>
function IsNotable(const ARow: TAtlasMatrixRow): Boolean;
begin
  Result := not (ARow.State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Pending]) or
    (ARow.Warnings + ARow.Hints > 0);
end;

/// <summary>Steht ASearch (klein geschrieben) in Projekt, Ziel oder einer Meldung der Zeile?</summary>
function Matches(const ARow: TAtlasMatrixRow; const ASearch: string): Boolean;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := (ASearch = '') or TAtlasBuildProjects.Title(ARow.Combo.Project).ToLower.Contains(ASearch) or
    (ARow.Combo.Platform + '/' + ARow.Combo.Config).ToLower.Contains(ASearch);
  if Result then
  begin
    Exit;
  end;
  for mMessage in TAtlasTwinView.Messages(ARow) do
  begin
    if (mMessage.Code + ' ' + mMessage.Text + ' ' + mMessage.FileName).ToLower.Contains(ASearch) then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasTwinView }

class function TAtlasTwinView.Tone(const ARow: TAtlasMatrixRow): TAtlasTwinTone;
begin
  case ARow.State of
    TAtlasMatrixState.Building: Result := TAtlasTwinTone.Active;
    TAtlasMatrixState.Failed, TAtlasMatrixState.NotBuilt: Result := TAtlasTwinTone.Bad;
    TAtlasMatrixState.Succeeded:
      if ARow.Warnings + ARow.Hints > 0 then
      begin
        Result := TAtlasTwinTone.Warn;
      end
      else
      begin
        Result := TAtlasTwinTone.Good;
      end;
  else
    Result := TAtlasTwinTone.Muted;
  end;
end;

class function TAtlasTwinView.MessageTone(const AMessage: TAtlasCompilerMessage): TAtlasTwinTone;
begin
  case AMessage.Severity of
    TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal: Result := TAtlasTwinTone.Bad;
    TAtlasCompilerSeverity.Warning: Result := TAtlasTwinTone.Warn;
  else
    Result := TAtlasTwinTone.Plain;
  end;
end;

class function TAtlasTwinView.Shown(const ARows: TArray<TAtlasMatrixRow>; AOnlyNotable: Boolean;
  const ASearch: string): TArray<Integer>;
var
  mSearch: string;
  mIndex: Integer;
begin
  Result := nil;
  mSearch := ASearch.Trim.ToLower;
  for mIndex := 0 to High(ARows) do
  begin
    if (not AOnlyNotable or IsNotable(ARows[mIndex])) and Matches(ARows[mIndex], mSearch) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasTwinView.FirstBad(const ARows: TArray<TAtlasMatrixRow>): Integer;
var
  mIndex: Integer;
begin
  Result := Min(0, High(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    if Tone(ARows[mIndex]) = TAtlasTwinTone.Bad then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasTwinView.IndexOf(const ARows: TArray<TAtlasMatrixRow>; const ARow: TAtlasMatrixRow): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARows) do
  begin
    if (ARows[mIndex].IsTestRun = ARow.IsTestRun) and SameText(ARows[mIndex].Combo.Project, ARow.Combo.Project) and
      SameText(ARows[mIndex].Combo.Platform, ARow.Combo.Platform) and
      SameText(ARows[mIndex].Combo.Config, ARow.Combo.Config) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasTwinView.Messages(const ARow: TAtlasMatrixRow): TArray<TAtlasCompilerMessage>;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := nil;
  for mMessage in ARow.Messages do
  begin
    if mMessage.Severity <> TAtlasCompilerSeverity.Info then
    begin
      Result := Result + [mMessage];
    end;
  end;
end;

class function TAtlasTwinView.Percent(const AState: TAtlasTwinRunState): Integer;
begin
  if AState.Total > 0 then
  begin
    Result := AState.Done * 100 div AState.Total;
  end
  else if (AState.Targets > 0) and (AState.Target > 0) then
  begin
    Result := (AState.Target - 1) * 100 div AState.Targets;
  end
  else
  begin
    Result := 0;
  end;
end;

class function TAtlasTwinView.MessagesHeight(ASpace, AWanted: Integer): Integer;
begin
  Result := Max(cMessagesMinimum, Min(AWanted, ASpace - cListMinimum));
end;

end.
