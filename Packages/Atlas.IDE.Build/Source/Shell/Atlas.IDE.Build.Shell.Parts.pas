/// <summary>Teile des Moduls Build-Werkzeuge, die auf beendete Compilerläufe hören, für die Feature-Tabelle von
/// Base.</summary>
/// <remarks>
/// Teile des Moduls Build-Werkzeuge, die auf beendete Compilerläufe hören (Feature-Tabelle von Base): Error Insight
/// vergleichen (#567), Hilfe bei internen Compilerfehlern (#566), Kosten einer Änderung im interface (#2636) und Marken
/// an den Editor-Reitern (#563). Sie stehen hier, damit Atlas.IDE.Build.Shell.Composition nicht alle Shell-Units
/// des Moduls einzeln einbindet. Den Scope des Moduls liefert die Composition über einen Rückruf, denn er entsteht erst
/// bei der Anmeldung.</remarks>
unit Atlas.IDE.Build.Shell.Parts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellParts = class
  public
    /// <summary>Die sechs Teile; AScope wird erst beim Start eines Teils gerufen.</summary>
    class function PostBuild(const AScope: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>; static;
    /// <summary>Eine Quelldatei wurde gespeichert (Kosten einer Änderung, #2636).</summary>
    class procedure FileSaved(const AFileName: string); static;
    /// <summary>Befehl „Alle Kombinationen bauen“ (#553) und ob er sichtbar ist.</summary>
    class procedure RunMatrix; static;
    /// <summary>Baut alle Kombinationen der ganzen Projektgruppe.</summary>
    class procedure RunMatrixGroup; static;
    /// <summary>Ist „Alle Kombinationen bauen“ angemeldet?</summary>
    class function MatrixVisible: Boolean; static;
    /// <summary>Befehl „Bau-Zwilling starten“ (#2303).</summary>
    class procedure RunTwin; static;
    /// <summary>Befehl „Bau-Zwilling“ für das Fenster, ohne zu bauen.</summary>
    class procedure ShowTwin; static;
    /// <summary>Farben des Fensters „Bau-Zwilling“ nach einem Themenwechsel neu setzen.</summary>
    class procedure TwinThemeChanged; static;
    /// <summary>Ist der Zwilling angemeldet?</summary>
    class function TwinVisible: Boolean; static;
    /// <summary>Befehl „Regellücken …“ (#3933) und ob er sichtbar ist.</summary>
    class procedure ShowRuleGaps; static;
    /// <summary>Sind die Regellücken angemeldet?</summary>
    class function RuleGapsVisible: Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Build.Shell.ErrorInsight,
  Atlas.IDE.Build.Shell.RuleGaps,
  Atlas.IDE.Build.Shell.InternalErrors,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Shell.TabMarkers,
  Atlas.IDE.Build.Shell.ChangeCost,
  Atlas.IDE.Build.Shell.Matrix,
  Atlas.IDE.Build.Shell.Twin;

var
  GScopeOf: TFunc<IAtlasModuleScope>;

{ Error Insight vergleichen (#567) }

procedure StartErrorInsight;
begin
  TAtlasBuildShellErrorInsight.Start(GScopeOf());
end;

procedure StopErrorInsight;
begin
  TAtlasBuildShellErrorInsight.Stop;
end;

{ Regellücken nach einem Bau (#3933) }

procedure StartRuleGaps;
begin
  TAtlasBuildShellRuleGaps.Start(GScopeOf());
end;

procedure StopRuleGaps;
begin
  TAtlasBuildShellRuleGaps.Stop;
end;

{ Hilfe bei internen Compilerfehlern (#566) }

procedure StartInternalErrors;
begin
  TAtlasBuildShellInternalErrors.Start(GScopeOf());
end;

procedure StopInternalErrors;
begin
  TAtlasBuildShellInternalErrors.Stop;
end;

{ Marken an den Editor-Reitern (#563) }

procedure StartTabMarkers;
begin
  TAtlasBuildShellTabMarkers.Start;
end;

procedure StopTabMarkers;
begin
  TAtlasBuildShellTabMarkers.Stop;
end;

{ Kosten einer Änderung im interface (#2636) }

procedure StartChangeCost;
begin
  TAtlasBuildShellChangeCost.Start(GScopeOf());
end;

procedure StopChangeCost;
begin
  TAtlasBuildShellChangeCost.Stop;
end;

{ Alle Kombinationen bauen (#553) }

procedure StartMatrix;
begin
  TAtlasBuildShellMatrix.Start;
end;

procedure StopMatrix;
begin
  TAtlasBuildShellMatrix.Stop;
end;

{ Bau-Zwilling (#2303) }

procedure StartTwin;
begin
  TAtlasBuildShellTwin.Start;
end;

procedure StopTwin;
begin
  TAtlasBuildShellTwin.Stop;
end;

{ TAtlasBuildShellParts }

class procedure TAtlasBuildShellParts.FileSaved(const AFileName: string);
begin
  TAtlasBuildShellChangeCost.FileSaved(AFileName);
  TAtlasBuildShellTwin.FileSaved;
end;

class procedure TAtlasBuildShellParts.RunMatrix;
begin
  TAtlasBuildShellMatrix.Run;
end;

class procedure TAtlasBuildShellParts.RunMatrixGroup;
begin
  TAtlasBuildShellMatrix.RunGroup;
end;

class procedure TAtlasBuildShellParts.RunTwin;
begin
  TAtlasBuildShellTwin.Run;
end;

class procedure TAtlasBuildShellParts.ShowTwin;
begin
  TAtlasBuildShellTwin.ShowWindow;
end;

class procedure TAtlasBuildShellParts.TwinThemeChanged;
begin
  TAtlasBuildShellTwin.ThemeChanged;
end;

class function TAtlasBuildShellParts.TwinVisible: Boolean;
begin
  Result := TAtlasBuildShellTwin.Started;
end;

class procedure TAtlasBuildShellParts.ShowRuleGaps;
begin
  TAtlasBuildShellRuleGaps.Show;
end;

class function TAtlasBuildShellParts.RuleGapsVisible: Boolean;
begin
  Result := TAtlasBuildShellRuleGaps.Started;
end;

class function TAtlasBuildShellParts.MatrixVisible: Boolean;
begin
  Result := TAtlasBuildShellMatrix.Started;
end;

class function TAtlasBuildShellParts.PostBuild(const AScope: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
begin
  GScopeOf := AScope;
  Result := [
    // Error Insight mit dem Compiler vergleichen (#567): Befehl auf Abruf und Statusfeld; der Teil hört auf beendete
    // Compilerläufe, solange er läuft.
    TAtlasFeaturePart.When('ErrorInsight',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildErrorInsightCheck;
      end, TAtlasBuildShellErrorInsight.Started, StartErrorInsight, StopErrorInsight),
    // Regellücken (#3933): ein Hörer auf bewertete Bauten und der Befehl auf Abruf, solange build.ruleGaps an ist; nach
    // einem Bau gehen die Compilermeldungen an den laufenden Server.
    TAtlasFeaturePart.When('RuleGaps',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildRuleGaps;
      end, TAtlasBuildShellRuleGaps.Started, StartRuleGaps, StopRuleGaps),
    // Hilfe bei internen Compilerfehlern (#566): ein Hörer auf beendete Compilerläufe und der Befehl auf Abruf, solange
    // build.internalErrorHelp an ist.
    TAtlasFeaturePart.When('InternalErrors',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildInternalErrorHelp;
      end, TAtlasBuildShellInternalErrors.Started, StartInternalErrors, StopInternalErrors),
    // Kosten einer Änderung im interface (#2636): ein Hörer auf beendete Compilerläufe und das Statusfeld, solange
    // build.interfaceChangeCost an ist; gefragt wird der Server nur beim Speichern einer Quelldatei.
    TAtlasFeaturePart.When('ChangeCost',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildInterfaceChangeCost;
      end, TAtlasBuildShellChangeCost.Started, StartChangeCost, StopChangeCost),
    // Marken an den Reitern des Editors (#563): ein Zeitgeber und je Editorfenster ein Haken; ausgeschaltet
    // (build.tabMarkers = off, „Keine“) läuft nichts und die IDE zeichnet ihre Reiter wie vorher.
    TAtlasFeaturePart.When('TabMarkers',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellTabMarkers.Wanted;
      end, TAtlasBuildShellTabMarkers.Started, StartTabMarkers, StopTabMarkers),
    // Alle Kombinationen bauen (#553): nur ein Befehl auf Abruf; der Teil gibt ihn frei und räumt beim Abmelden auf.
    TAtlasFeaturePart.When('Matrix',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := ALevel <> TAtlasSafeLevel.Minimal;
      end, TAtlasBuildShellMatrix.Started, StartMatrix, StopMatrix),
    // Bau-Zwilling (#2303): Befehle auf Abruf, ein Zeitgeber je Sekunde während eines Laufs und einer alle 5 s, der
    // die Auslöser prüft und das Statusfeld nachführt (in der Bau-IDE nicht); build.twin.enabled schaltet alles ab.
    TAtlasFeaturePart.When('Twin',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasBuildShellSettings.Current.BuildTwinEnabled;
      end, TAtlasBuildShellTwin.Started, StartTwin, StopTwin)];
end;

end.
