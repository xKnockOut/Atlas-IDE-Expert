/// <summary>Teile des Moduls Build-Werkzeuge rund um den Compilerlauf, für die Feature-Tabelle von Base.</summary>
/// <remarks>
/// Error Insight vergleichen (#567), Regellücken (#3933), Hilfe bei internen Compilerfehlern (#566) und Kosten einer
/// Änderung im interface (#2636) hören auf beendete bzw. bewertete Compilerläufe. Marken an den Editor-Reitern (#563),
/// „Alle Kombinationen bauen“ (#553) und der Bau-Zwilling (#2303) tun das nicht; sie laufen über Zeitgeber oder auf
/// Abruf. Die Teile stehen hier, damit Atlas.IDE.Build.Shell.Composition nicht alle Shell-Units des Moduls einzeln
/// einbindet; die Befehle dazu reicht die Unit an Atlas.IDE.Build.Shell.Commands durch.</remarks>
unit Atlas.IDE.Build.Shell.BuildParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellBuildParts = class
  public
    /// <summary>Die Teile; AScope bindet ihre Hörer und die Antworten des Servers an das Modul.</summary>
    class function Parts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>; static;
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
  Atlas.IDE.Build.Shell.ScopedStart,
  Atlas.IDE.Build.Shell.ErrorInsight,
  Atlas.IDE.Build.Shell.RuleGaps,
  Atlas.IDE.Build.Shell.InternalErrors,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Shell.TabMarkers,
  Atlas.IDE.Build.Shell.ChangeCost,
  Atlas.IDE.Build.Shell.Matrix,
  Atlas.IDE.Build.Shell.Twin;

{ TAtlasBuildShellBuildParts }

class procedure TAtlasBuildShellBuildParts.FileSaved(const AFileName: string);
begin
  TAtlasBuildShellChangeCost.FileSaved(AFileName);
  TAtlasBuildShellTwin.FileSaved;
end;

class procedure TAtlasBuildShellBuildParts.RunMatrix;
begin
  TAtlasBuildShellMatrix.Run;
end;

class procedure TAtlasBuildShellBuildParts.RunMatrixGroup;
begin
  TAtlasBuildShellMatrix.RunGroup;
end;

class procedure TAtlasBuildShellBuildParts.RunTwin;
begin
  TAtlasBuildShellTwin.Run;
end;

class procedure TAtlasBuildShellBuildParts.ShowTwin;
begin
  TAtlasBuildShellTwin.ShowWindow;
end;

class procedure TAtlasBuildShellBuildParts.TwinThemeChanged;
begin
  TAtlasBuildShellTwin.ThemeChanged;
end;

class function TAtlasBuildShellBuildParts.TwinVisible: Boolean;
begin
  Result := TAtlasBuildShellTwin.Started;
end;

class procedure TAtlasBuildShellBuildParts.ShowRuleGaps;
begin
  TAtlasBuildShellRuleGaps.Show;
end;

class function TAtlasBuildShellBuildParts.RuleGapsVisible: Boolean;
begin
  Result := TAtlasBuildShellRuleGaps.Started;
end;

class function TAtlasBuildShellBuildParts.MatrixVisible: Boolean;
begin
  Result := TAtlasBuildShellMatrix.Started;
end;

class function TAtlasBuildShellBuildParts.Parts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Error Insight mit dem Compiler vergleichen (#567): Befehl auf Abruf und Statusfeld; der Teil hört auf beendete
    // Compilerläufe, solange er läuft.
    TAtlasFeaturePart.When('ErrorInsight',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildErrorInsightCheck;
      end, TAtlasBuildShellErrorInsight.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellErrorInsight.Start, AScope), TAtlasBuildShellErrorInsight.Stop),
    // Regellücken (#3933): ein Hörer auf bewertete Bauten und der Befehl auf Abruf, solange build.ruleGaps an ist; nach
    // einem Bau gehen die Compilermeldungen an den laufenden Server.
    TAtlasFeaturePart.When('RuleGaps',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildRuleGaps;
      end, TAtlasBuildShellRuleGaps.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellRuleGaps.Start, AScope), TAtlasBuildShellRuleGaps.Stop),
    // Hilfe bei internen Compilerfehlern (#566): ein Hörer auf beendete Compilerläufe und der Befehl auf Abruf, solange
    // build.internalErrorHelp an ist.
    TAtlasFeaturePart.When('InternalErrors',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildInternalErrorHelp;
      end, TAtlasBuildShellInternalErrors.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellInternalErrors.Start, AScope), TAtlasBuildShellInternalErrors.Stop),
    // Kosten einer Änderung im interface (#2636): ein Hörer auf beendete Compilerläufe und das Statusfeld, solange
    // build.interfaceChangeCost an ist; gefragt wird der Server nur beim Speichern einer Quelldatei.
    TAtlasFeaturePart.When('ChangeCost',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellSettings.Current.BuildInterfaceChangeCost;
      end, TAtlasBuildShellChangeCost.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellChangeCost.Start, AScope), TAtlasBuildShellChangeCost.Stop),
    // Marken an den Reitern des Editors (#563): ein Zeitgeber und je Editorfenster ein Haken; ausgeschaltet
    // (build.tabMarkers = off, „Keine“) läuft nichts und die IDE zeichnet ihre Reiter wie vorher.
    TAtlasFeaturePart.When('TabMarkers',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellTabMarkers.Wanted;
      end, TAtlasBuildShellTabMarkers.Started, TAtlasBuildShellTabMarkers.Start, TAtlasBuildShellTabMarkers.Stop),
    // Alle Kombinationen bauen (#553): nur ein Befehl auf Abruf; der Teil gibt ihn frei und räumt beim Abmelden auf.
    TAtlasFeaturePart.When('Matrix',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := ALevel <> TAtlasSafeLevel.Minimal;
      end, TAtlasBuildShellMatrix.Started, TAtlasBuildShellMatrix.Start, TAtlasBuildShellMatrix.Stop),
    // Bau-Zwilling (#2303): Befehle auf Abruf, ein Zeitgeber je Sekunde während eines Laufs und einer alle 5 s, der
    // die Auslöser prüft und das Statusfeld nachführt (in der Bau-IDE nicht); build.twin.enabled schaltet alles ab.
    TAtlasFeaturePart.When('Twin',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasBuildShellSettings.Current.BuildTwinEnabled;
      end, TAtlasBuildShellTwin.Started, TAtlasBuildShellTwin.Start, TAtlasBuildShellTwin.Stop)];
end;

end.
