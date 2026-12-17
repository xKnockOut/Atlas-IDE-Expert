/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.InlineCaption: Datentypen und die Schnittstelle der Logik, über die das
/// Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.InlineCaption (#3093): Datentypen und die Schnittstelle der Logik, über die das
/// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.InlineCaption;

interface

uses
  System.SysUtils,
  System.Types;

type
  TAtlasCaptionStop = record
    Name: string;
    Parent: string;
    /// <summary>TabOrder von der Wurzel bis zur Komponente; leer bei Steuerelementen ohne Fenster (Labels).</summary>
    TabPath: TArray<Integer>;
    FocusControl: string;
    Top: Integer;
    Left: Integer;
    /// <summary>Komponente AName im Parent AParent mit dem Pfad ihrer TabOrder ATabPath und Lage.</summary>
    class function Create(const AName, AParent: string; const ATabPath: TArray<Integer>;
      const AFocusControl: string; ATop, ALeft: Integer): TAtlasCaptionStop; static;
  end;
{$SCOPEDENUMS ON}
  /// <summary>Wo der Text einer Komponente steht: GroupBox oben im Rahmen, Registerseite im Reiter darüber,
  /// Label und Eingabefeld auf der ganzen Fläche, sonst senkrecht in der Mitte.</summary>
  TAtlasCaptionHolder = (Other, GroupBox, TabSheet, TextControl);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Übernahme: alter Text und, wenn die Breite mitwuchs, die alte Lage.</summary>
  TAtlasCaptionChange = record
    FormFile: string;
    Component: string;
    Path: string;
    OldText: string;
    OldBounds: TRect;
    Resized: Boolean;
  end;

  /// <summary>Übernahmen für „Beschriftung rückgängig“, je Formulardatei der letzte zuerst.</summary>
  TAtlasCaptionHistory = record
    Changes: TArray<TAtlasCaptionChange>;
    /// <summary>Legt die Änderung AChange oben auf den Verlauf.</summary>
    procedure Push(const AChange: TAtlasCaptionChange);
    /// <summary>Gehört die letzte Übernahme zur Formulardatei (ohne Groß-/Kleinschreibung)?</summary>
    function CanUndo(const AFormFile: string): Boolean;
    /// <summary>Nimmt die letzte Änderung in AChange vom Verlauf; False, wenn er leer ist.</summary>
    function Pop(out AChange: TAtlasCaptionChange): Boolean;
  end;

  /// <summary>Logik von TAtlasCaptionLayout für das Hosting.</summary>
  IAtlasCaptionLayout = interface
    /// <summary>Bearbeitet APath einen Spaltentitel (Columns[…])?</summary>
    ['{D5A819FB-4019-486E-B040-26D9D73FC502}']
    function IsColumn(const APath: string): Boolean;
    /// <summary>Linke Kante der Spalte AIndex; AStart: Breite des Indikators, ALine: Breite der Linien.</summary>
    function ColumnLeft(const AWidths: TArray<Integer>; AStart, ALine, AIndex: Integer): Integer;
    /// <summary>Eingabefeld über dem Text in ABounds (Bildschirm): ABand ist die Höhe einer Textzeile, AIndent der
    /// Einzug im Rahmen der GroupBox.</summary>
    function EditorBand(const ABounds: TRect; AHolder: TAtlasCaptionHolder; ABand, AIndent: Integer): TRect;
    /// <summary>Lage mit der neuen Breite AWidth; nur rechts verankert wächst sie nach links.</summary>
    function Fitted(const ABounds: TRect; AWidth: Integer; ARightAnchored: Boolean): TRect;
    /// <summary>Liegt AUp höchstens ADragX/ADragY von ADown entfernt (Klick ohne Ziehen)?</summary>
    function WithinDrag(const ADown, AUp: TPoint; ADragX, ADragY: Integer): Boolean;
  end;

  /// <summary>Logik von TAtlasInlineCaption für das Hosting.</summary>
  IAtlasInlineCaption = interface
    /// <summary>Eigenschaft für eine Komponente mit der Klassenkette AClassChain (eigene Klasse zuerst); AHasCaption:
    /// sie hat eine veröffentlichte Caption. Leer: keine Bearbeitung.</summary>
    ['{74DB5482-6474-4F6C-B23A-7561E03FC4FC}']
    function PropertyFor(const AClassChain: TArray<string>; AHasCaption: Boolean;
      const AMap: string): string;
    /// <summary>Spaltentitel AIndex aus cColumnTitle.</summary>
    function ColumnPath(AIndex: Integer): string;
    /// <summary>Text und TextHint tauschen (Strg+H); andere Pfade bleiben.</summary>
    function Toggled(const APath: string): string;
    /// <summary>Namen in Tab-Reihenfolge.</summary>
    function Order(const AStops: TArray<TAtlasCaptionStop>): TArray<string>;
    /// <summary>Nächster (ABack: vorheriger) Name nach ACurrent in AOrder, am Ende wieder vorn; leer, wenn es keinen
    /// anderen gibt.</summary>
    function Next(const AOrder: TArray<string>; const ACurrent: string; ABack: Boolean): string;
    /// <summary>Spalte unter AX (Client des Grids); AStart: Breite des Indikators, ALine: Breite der Linien. -1
    /// außerhalb.</summary>
    function ColumnAt(AX: Integer; const AWidths: TArray<Integer>; AStart, ALine: Integer): Integer;
    /// <summary>Darf Umschalt+Enter einen Zeilenumbruch einfügen?</summary>
    function CanBreak(AWordWrap: Boolean; const AText: string): Boolean;
    /// <summary>Indizes der anderen Texte mit demselben Tastenkürzel wie ATexts[AIndex].</summary>
    function Duplicates(const ATexts: TArray<string>; AIndex: Integer): TArray<Integer>;
    /// <summary>Breite des Eingabefelds: mindestens die der Komponente, sonst Text und Rand.</summary>
    function EditorWidth(AComponentWidth, ATextWidth, APadding: Integer): Integer;
  end;

implementation

uses
  System.Math;


{ TAtlasCaptionStop }

class function TAtlasCaptionStop.Create(const AName, AParent: string; const ATabPath: TArray<Integer>;
  const AFocusControl: string; ATop, ALeft: Integer): TAtlasCaptionStop;
begin
  Result.Name := AName;
  Result.Parent := AParent;
  Result.TabPath := ATabPath;
  Result.FocusControl := AFocusControl;
  Result.Top := ATop;
  Result.Left := ALeft;
end;

{ TAtlasCaptionHistory }

procedure TAtlasCaptionHistory.Push(const AChange: TAtlasCaptionChange);
begin
  SetLength(Changes, Length(Changes) + 1);
  Changes[High(Changes)] := AChange;
end;

function TAtlasCaptionHistory.CanUndo(const AFormFile: string): Boolean;
begin
  Result := (Length(Changes) > 0) and SameText(Changes[High(Changes)].FormFile, AFormFile);
end;

function TAtlasCaptionHistory.Pop(out AChange: TAtlasCaptionChange): Boolean;
begin
  Result := Length(Changes) > 0;
  if Result then
  begin
    AChange := Changes[High(Changes)];
    SetLength(Changes, Length(Changes) - 1);
  end;
end;

end.
