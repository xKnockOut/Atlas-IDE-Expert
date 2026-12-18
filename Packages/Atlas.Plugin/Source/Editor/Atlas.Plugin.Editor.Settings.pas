/// <summary>Einstellungen des Plugins für die Editor-Funktionen, gelesen über TAtlasSettings.</summary>
/// <remarks>
/// Einstellungen des Plugins für die Editor-Funktionen (#2929): liest über TAtlasSettings
/// (Atlas.Plugin.Settings.Access), dessen Quelle Base setzt (#3093). Ohne Quelle gelten die Vorgaben, Update tut
/// dann nichts.
/// Die Schalter für häufige Abfragen beim Zeichnen und bei jedem Tastendruck (Inlay-Hints, Blockende, Rekursion,
/// Atlas-Spalte, gleicher Text, Austrittspunkte, neu zugewiesene Variablen, Problem-Markierungen) lesen eine Kopie
/// der wirksamen Werte, die erst bei neuer Revision der Quelle neu geholt wird. Jeder Schalter gilt nur mit
/// eingeschaltetem Plugin. Schalter und CurrentRef nur im Hauptthread.
/// </remarks>
unit Atlas.Plugin.Editor.Settings;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.SelectionMatches;

type
  TAtlasEditorSettings = class
  public
    /// <summary>Wirksame Werte: gespeichert, darüber die Sitzungswerte der Schnellschalter (#604).</summary>
    class function Current: TAtlasPluginSettings; static;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte; Grundlage für Update.</summary>
    class function Stored: TAtlasPluginSettings; static;
    /// <summary>Übernimmt und speichert ASettings (gespeicherte Werte, ohne Sitzungswerte).</summary>
    class procedure Update(const ASettings: TAtlasPluginSettings); static;
    /// <summary>Sitzungswert des Schnellschalters AKey (#604); ohne Quelle oder Sitzungswert False.</summary>
    class function SessionValue(const AKey: string; out AValue: Boolean): Boolean; static;
    /// <summary>Setzt den Sitzungswert des Schnellschalters AKey; ohne Quelle nichts.</summary>
    class procedure PutSessionValue(const AKey: string; AValue: Boolean); static;
    /// <summary>Nimmt den Sitzungswert des Schnellschalters AKey zurück; ohne Quelle nichts.</summary>
    class procedure DropSessionValue(const AKey: string); static;
    /// <summary>Beschriftung des Schnellschalters AKey; '' ohne Quelle, Schalter oder Beschriftung.</summary>
    class function ToggleCaption(const AKey: string): string; static;
    /// <summary>Nach geänderten Schaltern die Strukturhervorhebung der IDE abgleichen; ohne Quelle nichts.</summary>
    class procedure SyncIde; static;
    /// <summary>Wirksame Werte ohne erneute Kopie, solange sich die Revision der Quelle nicht ändert; nur lesen,
    /// nur im Hauptthread.</summary>
    class function CurrentRef: PAtlasPluginSettings; static;
    /// <summary>Plugin eingeschaltet und Inlay-Hints an.</summary>
    class function InlayHintsOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Typmarken an (#453).</summary>
    class function InlayTypeHintsOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Include-Symbole hinter {$I} an (#860).</summary>
    class function InlayDefineHintsOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Codes von Steuerzeichen an (#862).</summary>
    class function InlayCharHintsOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Marken „braucht kein Self“ an (#686).</summary>
    class function InlayMethodHintsOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Blockende-Beschriftungen an (#620).</summary>
    class function BlockEndLabelsOn: Boolean; static;
    /// <summary>editor.blockEndLabels.minLines (#620): Blöcke ab so vielen Zeilen bekommen eine Beschriftung.
    /// </summary>
    class function BlockEndLabelsMinLines: Integer; static;
    /// <summary>Plugin eingeschaltet und Rekursionssymbole an (#623).</summary>
    class function RecursionMarkersOn: Boolean; static;
    /// <summary>editor.recursionMarkers.depth (#623).</summary>
    class function RecursionMarkersDepth: Integer; static;
    /// <summary>Plugin eingeschaltet und Atlas-Spalte in der Zeilenleiste an (#768).</summary>
    class function GutterColumnOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und gleichen Text hervorheben an (#709); AOptions und ANavigateF3 aus
    /// highlight.selectionMatches.*.</summary>
    class function SelectionMatchesOn(out AOptions: TAtlasSelectionMatchOptions; out ANavigateF3: Boolean): Boolean;
      static;
    /// <summary>Plugin eingeschaltet und Austrittspunkte hervorheben an (#698); die Schalter aus
    /// editor.exitPoints.*.</summary>
    class function ExitPointsOn(out AExceptions, ALoops, ABadge: Boolean): Boolean; static;
    /// <summary>Plugin eingeschaltet und neu zugewiesene Variablen unterstreichen an (#712); Arten, Linie und Farbe
    /// aus highlight.reassigned.*.</summary>
    class function ReassignedOn(out ATargets, AStyle, AColor: string): Boolean; static;
    /// <summary>Plugin eingeschaltet und Problem-Markierungen an.</summary>
    class function ProblemMarksOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Marken folgen ihrer Zeile sofort (#1818, editor.trackLines).</summary>
    class function TrackLinesOn: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access;

{ TAtlasEditorSettings }

class function TAtlasEditorSettings.Current: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

class function TAtlasEditorSettings.Stored: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Stored;
end;

class procedure TAtlasEditorSettings.Update(const ASettings: TAtlasPluginSettings);
begin
  TAtlasSettings.Update(ASettings);
end;

class function TAtlasEditorSettings.SessionValue(const AKey: string; out AValue: Boolean): Boolean;
begin
  Result := TAtlasSettings.SessionValue(AKey, AValue);
end;

class procedure TAtlasEditorSettings.PutSessionValue(const AKey: string; AValue: Boolean);
begin
  TAtlasSettings.PutSessionValue(AKey, AValue);
end;

class procedure TAtlasEditorSettings.DropSessionValue(const AKey: string);
begin
  TAtlasSettings.DropSessionValue(AKey);
end;

class function TAtlasEditorSettings.ToggleCaption(const AKey: string): string;
begin
  Result := TAtlasSettings.ToggleCaption(AKey);
end;

class procedure TAtlasEditorSettings.SyncIde;
begin
  TAtlasSettings.SyncIde;
end;

class function TAtlasEditorSettings.CurrentRef: PAtlasPluginSettings;
begin
  Result := TAtlasSettings.CurrentRef;
end;

class function TAtlasEditorSettings.InlayHintsOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.InlayHints;
end;

class function TAtlasEditorSettings.InlayTypeHintsOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.InlayTypeHints;
end;

class function TAtlasEditorSettings.InlayDefineHintsOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.InlayDefineHints;
end;

class function TAtlasEditorSettings.InlayCharHintsOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.InlayCharHints;
end;

class function TAtlasEditorSettings.InlayMethodHintsOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.InlayMethodHints;
end;

class function TAtlasEditorSettings.BlockEndLabelsOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.BlockEndLabels;
end;

class function TAtlasEditorSettings.BlockEndLabelsMinLines: Integer;
begin
  Result := CurrentRef.BlockEndLabelsMinLines;
end;

class function TAtlasEditorSettings.RecursionMarkersOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.RecursionMarkers;
end;

class function TAtlasEditorSettings.RecursionMarkersDepth: Integer;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.RecursionMarkersDepth;
end;

class function TAtlasEditorSettings.GutterColumnOn: Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  Result := mSettings.Enabled and mSettings.GutterColumn;
end;

class function TAtlasEditorSettings.SelectionMatchesOn(out AOptions: TAtlasSelectionMatchOptions;
  out ANavigateF3: Boolean): Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  AOptions.MinLength := mSettings.SelectionMatchesMinLength;
  AOptions.CaseSensitive := mSettings.SelectionMatchesCaseSensitive;
  AOptions.WholeWord := mSettings.SelectionMatchesWholeWord;
  AOptions.MaxMatches := mSettings.SelectionMatchesMaxMatches;
  ANavigateF3 := mSettings.SelectionMatchesNavigateF3;
  Result := mSettings.Enabled and mSettings.SelectionMatches;
end;

class function TAtlasEditorSettings.ExitPointsOn(out AExceptions, ALoops, ABadge: Boolean): Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  AExceptions := mSettings.ExitPointsExceptions;
  ALoops := mSettings.ExitPointsLoops;
  ABadge := mSettings.ExitPointsBadge;
  Result := mSettings.Enabled and mSettings.ExitPoints;
end;

class function TAtlasEditorSettings.ReassignedOn(out ATargets, AStyle, AColor: string): Boolean;
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := CurrentRef;
  ATargets := mSettings.ReassignedTargets;
  AStyle := mSettings.ReassignedStyle;
  AColor := mSettings.ReassignedColor;
  Result := mSettings.Enabled and mSettings.Reassigned;
end;

class function TAtlasEditorSettings.ProblemMarksOn: Boolean;
begin
  Result := CurrentRef.ProblemMarksOn;
end;

class function TAtlasEditorSettings.TrackLinesOn: Boolean;
begin
  Result := CurrentRef.TrackLinesOn;
end;

end.
