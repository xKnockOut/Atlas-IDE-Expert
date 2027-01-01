/// <summary>Vertrag des Features Faltungen: Regionen, Rechnung für das Hosting und Befehle für Menü und
/// Befehlspalette.</summary>
/// <remarks>
/// Vertrag des Features Faltungen (#1814, editor.regionFolds): Typen der Regionen, die Rechnung als Interface für
/// das Hosting (IAtlasRegionFolds) und die Befehle als Methodenreferenzen für Menü und Befehle
/// (TAtlasRegionFoldActions, TAtlasBlockFoldActions). Die Rechnung steht in
/// Atlas.IDE.Editor.Folds.Internals.Regions, die Composition des Features reicht sie dem Hosting; die der großen
/// Blöcke steht in Atlas.IDE.Editor.Folds.Contract.Blocks.</remarks>
unit Atlas.IDE.Editor.Folds.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Keep: beim Öffnen nichts ändern (Befehle bleiben); Collapse/Expand: beim Öffnen alle zu- bzw.
  /// aufklappen; Off: weder beim Öffnen noch Befehle.</summary>
  TAtlasRegionFoldMode = (Keep, Collapse, Expand, Off);
  // Reihenfolge wie cAtlasRegionFoldModes (Atlas.Plugin.Settings.Exchange).
{$SCOPEDENUMS OFF}

  /// <summary>Eine Region: Kopf- und Schlusszeile (1-basiert), Tiefe 0 = äußerste.</summary>
  TAtlasRegion = record
    StartLine: Integer;
    EndLine: Integer;
    Depth: Integer;
    /// <summary>Region von Zeile AStartLine bis AEndLine in Schachteltiefe ADepth.</summary>
    class function Create(AStartLine, AEndLine, ADepth: Integer): TAtlasRegion; static;
    /// <summary>Liegt ALine in der Region (Kopf- und Schlusszeile eingeschlossen)?</summary>
    function Contains(ALine: Integer): Boolean;
  end;

  /// <summary>Rechnung der Regionen für das Hosting.</summary>
  IAtlasRegionFolds = interface
    ['{F41081CA-61CD-40CF-8149-20F0C4A38E4D}']
    /// <summary>Modus zum Wert der Einstellung; Unbekanntes gilt als Keep.</summary>
    function ModeOf(const AValue: string): TAtlasRegionFoldMode;
    /// <summary>Pascal-Datei, in der die IDE Regionen faltet (.pas, .dpr, .dpk, .inc)?</summary>
    function IsPascal(const AFileName: string): Boolean;
    /// <summary>Regionen im Text, nach Kopfzeile geordnet.</summary>
    function Find(const AText: string): TArray<TAtlasRegion>;
    /// <summary>Kopfzeilen, auf die das Hosting nacheinander die Marke setzt (siehe TAtlasRegionFolds.Order).
    /// </summary>
    function Order(const ARegions: TArray<TAtlasRegion>; AMode: TAtlasRegionFoldMode;
      AKeepLine: Integer): TArray<Integer>;
    /// <summary>Wohin die Marke nach dem Zuklappen aller Regionen gehört.</summary>
    function VisibleLine(const ARegions: TArray<TAtlasRegion>; ALine: Integer): Integer;
  end;

  /// <summary>Befehle des Features für Menü und Befehlspalette; leer (Default), solange das Feature nicht läuft.
  /// </summary>
  TAtlasRegionFoldActions = record
    /// <summary>editor.regionFolds nicht off und Atlas an?</summary>
    Enabled: TFunc<Boolean>;
    CollapseAll: TProc;
    ExpandAll: TProc;
    /// <summary>Aus EditorViewActivated: eine frisch geöffnete Datei nach der Pause klappen.</summary>
    ViewActivated: TProc;
    /// <summary>Enabled gesetzt und wahr?</summary>
    function IsEnabled: Boolean;
  end;

  /// <summary>Befehle „Große Blöcke einklappen“ (#2795) für Menü und Befehlspalette; leer (Default), solange das
  /// Feature nicht läuft.</summary>
  TAtlasBlockFoldActions = record
    /// <summary>editor.blockFolds an und Atlas an?</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Atlas.FoldBlock: innersten großen Block um die Schreibmarke zuklappen.</summary>
    FoldAtCursor: TProc;
    /// <summary>Atlas.FoldLargeBlocks: alle äußeren großen Blöcke der Datei zuklappen.</summary>
    FoldLarge: TProc;
    /// <summary>Atlas.UnfoldBlocks: aufklappen und alle Marken herausnehmen.</summary>
    UnfoldAll: TProc;
    /// <summary>Enabled gesetzt und wahr?</summary>
    function IsEnabled: Boolean;
  end;

implementation

{ TAtlasRegion }

class function TAtlasRegion.Create(AStartLine, AEndLine, ADepth: Integer): TAtlasRegion;
begin
  Result.StartLine := AStartLine;
  Result.EndLine := AEndLine;
  Result.Depth := ADepth;
end;

function TAtlasRegion.Contains(ALine: Integer): Boolean;
begin
  Result := (ALine >= StartLine) and (ALine <= EndLine);
end;

{ TAtlasRegionFoldActions }

function TAtlasRegionFoldActions.IsEnabled: Boolean;
begin
  Result := Assigned(Enabled) and Enabled();
end;

{ TAtlasBlockFoldActions }

function TAtlasBlockFoldActions.IsEnabled: Boolean;
begin
  Result := Assigned(Enabled) and Enabled();
end;

end.
