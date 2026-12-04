unit Atlas.IDE.Designer.Forms.Contract.InlineCaption;

// Vertrag zu Atlas.IDE.Designer.Forms.InlineCaption (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    procedure Push(const AChange: TAtlasCaptionChange);
    /// <summary>Gehört die letzte Übernahme zur Formulardatei (ohne Groß-/Kleinschreibung)?</summary>
    function CanUndo(const AFormFile: string): Boolean;
    function Pop(out AChange: TAtlasCaptionChange): Boolean;
  end;

  /// <summary>Logik von TAtlasCaptionLayout für das Hosting.</summary>
  IAtlasCaptionLayout = interface
    ['{D5A819FB-4019-486E-B040-26D9D73FC502}']
    function IsColumn(const APath: string): Boolean;
    function ColumnLeft(const AWidths: TArray<Integer>; AStart, ALine, AIndex: Integer): Integer;
    function EditorBand(const ABounds: TRect; AHolder: TAtlasCaptionHolder; ABand, AIndent: Integer): TRect;
    function Fitted(const ABounds: TRect; AWidth: Integer; ARightAnchored: Boolean): TRect;
    function WithinDrag(const ADown, AUp: TPoint; ADragX, ADragY: Integer): Boolean;
  end;

  /// <summary>Logik von TAtlasInlineCaption für das Hosting.</summary>
  IAtlasInlineCaption = interface
    ['{74DB5482-6474-4F6C-B23A-7561E03FC4FC}']
    function PropertyFor(const AClassChain: TArray<string>; AHasCaption: Boolean;
      const AMap: string): string;
    function ColumnPath(AIndex: Integer): string;
    function Toggled(const APath: string): string;
    function Order(const AStops: TArray<TAtlasCaptionStop>): TArray<string>;
    function Next(const AOrder: TArray<string>; const ACurrent: string; ABack: Boolean): string;
    function ColumnAt(AX: Integer; const AWidths: TArray<Integer>; AStart, ALine: Integer): Integer;
    function CanBreak(AWordWrap: Boolean; const AText: string): Boolean;
    function Duplicates(const ATexts: TArray<string>; AIndex: Integer): TArray<Integer>;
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
