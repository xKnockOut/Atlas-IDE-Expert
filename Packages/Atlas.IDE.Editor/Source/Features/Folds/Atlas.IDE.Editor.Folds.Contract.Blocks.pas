/// <summary>Vertrag der Faltung großer Anweisungsblöcke: Blöcke, Marken und ihre Rechnung für das Hosting.</summary>
/// <remarks>
/// Vertrag von „Große Anweisungsblöcke einklappen“ (#2795, editor.blockFolds). Die Rechnung steht in
/// Atlas.IDE.Editor.Folds.Internals.Blocks, die Composition des Features reicht sie dem Hosting. Zeilen 0-basiert wie
/// im LSP.</remarks>
unit Atlas.IDE.Editor.Folds.Contract.Blocks;

interface

uses
  System.JSON,
  Atlas.Text.Lines.Contract,
  Atlas.Plugin.Editor.Contract;

const
  /// <summary>Anfrage an den Server nach den Blöcken einer Datei.</summary>
  cAtlasBlockFoldsMethod = 'atlas/blockFolds';

type
  /// <summary>Ein Block, wie der Server ihn meldet.</summary>
  TAtlasBlockFold = record
    /// <summary>if, else, for, while, with, case, on, try, repeat oder begin.</summary>
    Kind: string;
    /// <summary>Kopf des Blocks, Text der Region.</summary>
    Caption: string;
    /// <summary>Hinter dem öffnenden Token: hier beginnt die Region.</summary>
    OpenPos: TTextPosition;
    /// <summary>Hinter dem schließenden Token: hier endet die Region.</summary>
    ClosePos: TTextPosition;
    /// <summary>Zahl der Zeilen des Blocks, Kopf- und Schlusszeile eingeschlossen.</summary>
    function LineCount: Integer;
    /// <summary>Liegt ALine (0-basiert) im Block, Kopf- und Schlusszeile eingeschlossen?</summary>
    function Contains(ALine: Integer): Boolean;
  end;

  /// <summary>Eine Marke von Atlas im Text.</summary>
  TAtlasBlockMarker = record
    /// <summary>Zeichenversatz (0-basiert) und Länge der Marke.</summary>
    Start: Integer;
    Count: Integer;
    /// <summary>Zeile (0-basiert).</summary>
    Line: Integer;
    /// <summary>Anfangsmarke (OpenMarker) oder Schlussmarke (cClose)?</summary>
    Opening: Boolean;
  end;

  /// <summary>Ein gefalteter Block: passende Anfangs- und Schlussmarke.</summary>
  TAtlasFoldedBlock = record
    Open: TAtlasBlockMarker;
    Close: TAtlasBlockMarker;
    /// <summary>Liegt ALine (0-basiert) zwischen Anfangs- und Schlussmarke?</summary>
    function Contains(ALine: Integer): Boolean;
  end;

  /// <summary>Rechnung der Blöcke und Marken für das Hosting.</summary>
  IAtlasBlockFolds = interface
    ['{E31A88CF-9097-4A37-871A-4D941CA3001B}']
    /// <summary>Parameter der Anfrage für die Datei AUri.</summary>
    function Params(const AUri: string): string;
    /// <summary>Blöcke aus der Antwort {"blocks": [...]}; Unvollständiges wird übergangen.</summary>
    function FromJson(const AValue: TJSONValue): TArray<TAtlasBlockFold>;
    /// <summary>Innerster Block um ALine (0-basiert) mit mindestens AMinLines Zeilen; -1 ohne.</summary>
    function Innermost(const ABlocks: TArray<TAtlasBlockFold>; ALine, AMinLines: Integer): Integer;
    /// <summary>Blöcke ab AMinLines Zeilen, die in keinem anderen solchen liegen.</summary>
    function Large(const ABlocks: TArray<TAtlasBlockFold>; AMinLines: Integer): TArray<TAtlasBlockFold>;
    /// <summary>Marken von Atlas in AText, nach Versatz.</summary>
    function Markers(const AText: string): TArray<TAtlasBlockMarker>;
    /// <summary>Paare aus Anfangs- und Schlussmarke, außen vor innen; übrige Marken gehören zu keinem Paar.</summary>
    function Folded(const AMarkers: TArray<TAtlasBlockMarker>): TArray<TAtlasFoldedBlock>;
    /// <summary>Einfügungen für ABlocks in AText, aufsteigend; Blöcke, hinter deren Anfang schon eine
    /// Region (von Atlas oder von Hand) steht, bleiben aus.</summary>
    function FoldEdits(const AText: string; const ABlocks: TArray<TAtlasBlockFold>): TAtlasTextEdits;
    /// <summary>Löschungen der Marken AMarkers, aufsteigend.</summary>
    function RemoveEdits(const AMarkers: TArray<TAtlasBlockMarker>): TAtlasTextEdits;
  end;

implementation

{ TAtlasBlockFold }

function TAtlasBlockFold.LineCount: Integer;
begin
  Result := ClosePos.Line - OpenPos.Line + 1;
end;

function TAtlasBlockFold.Contains(ALine: Integer): Boolean;
begin
  Result := (ALine >= OpenPos.Line) and (ALine <= ClosePos.Line);
end;

{ TAtlasFoldedBlock }

function TAtlasFoldedBlock.Contains(ALine: Integer): Boolean;
begin
  Result := (ALine >= Open.Line) and (ALine <= Close.Line);
end;

end.
