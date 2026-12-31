/// <summary>Umsetzung des Vertrags der Inlay-Hints über die Logik ohne Fenster.</summary>
/// <remarks>
/// Umsetzung des Vertrags der Inlay-Hints (#3093): reicht an die Logik ohne Fenster weiter (TAtlasInlayPlan,
/// TAtlasInlayPillHits, TAtlasInlayHintStore). Die Komposition des Moduls legt TAtlasInlayRules an und gibt sie dem
/// Zeichner im Editor; Speicher und Klickflächen entstehen über NewStore und NewHits.</remarks>
unit Atlas.IDE.Editor.InlayHints.Providers.Rules;

interface

uses
  System.Classes,
  Atlas.IDE.Editor.InlayHints.Contract;

type
  TAtlasInlayRules = class(TInterfacedObject, IAtlasInlayRules)
  public
    /// <inheritdoc/>
    function IsSource(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function FetchDue(AHasView, AChanged: Boolean; AQuietMs: UInt64; ARetryReached, ACodeInFront: Boolean): Boolean;
    /// <inheritdoc/>
    procedure VisibleLines(ATopRow, ARows: Integer; out AFirst, ALast: Integer);
    /// <inheritdoc/>
    function KeepShown(var AHints: TAtlasInlayLine; AOn: TAtlasInlayKinds; AEndOn: Boolean;
      const AHidden: TAtlasInlayHiddenFunc): Boolean;
    /// <inheritdoc/>
    function SameLine(const AEditorLine, AStored: string; ATabWidth: Integer): Boolean;
    /// <inheritdoc/>
    function TailColumn(const AStored: string; ATabWidth: Integer): Integer;
    /// <inheritdoc/>
    function FontSize(AEditorSize: Integer): Integer;
    /// <inheritdoc/>
    function CountsAsClick(ALeft: Boolean; AShift: TShiftState): Boolean;
    /// <inheritdoc/>
    function HitStillShown(const AHit: TAtlasInlayPillHit; AEndOn, AMethodOn, AMethodStored: Boolean;
      AMethodCharacter: Integer): Boolean;
    /// <inheritdoc/>
    function NewStore: IAtlasInlayHintStore;
    /// <inheritdoc/>
    function NewHits: IAtlasInlayPillHits;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Editor.InlayHints.Internals.Plan,
  Atlas.IDE.Editor.InlayHints.Internals.Store;

type
  /// <summary>Speicher der Marken hinter dem Vertrag; besitzt den TAtlasInlayHintStore.</summary>
  TInlayStore = class(TInterfacedObject, IAtlasInlayHintStore)
  private
    FStore: TAtlasInlayHintStore;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure SetText(const AFileName, AText: string);
    function Missing(const AFileName: string; AFirst, ALast: Integer; out AFrom, ATo: Integer): Boolean;
    procedure Put(const AFileName, AText: string; AFrom, ATo: Integer; const AHints: TArray<TAtlasInlayHint>);
    function MethodOnLine(const AFileName: string; ALine: Integer; out ACharacter: Integer): Boolean;
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    function StoredLine(const AFileName: string; ALine: Integer; const ATexts: TAtlasInlayTexts;
      out AHints: TAtlasInlayLine): Boolean;
  end;

  /// <summary>Gemerkte Klickflächen hinter dem Vertrag.</summary>
  TInlayHits = class(TInterfacedObject, IAtlasInlayPillHits)
  private
    FHits: TAtlasInlayPillHits;
  public
    procedure Remember(const AHit: TAtlasInlayPillHit);
    procedure Clear;
    function Count: Integer;
    function Find(const AFileName: string; ATopRow: Integer; const APoint: TPoint;
      const AShown: TAtlasInlayHitShownFunc; out AHit: TAtlasInlayPillHit): Boolean;
  end;

{ TInlayStore }

constructor TInlayStore.Create;
begin
  inherited Create;
  FStore := TAtlasInlayHintStore.Create;
end;

destructor TInlayStore.Destroy;
begin
  FStore.Free;
  inherited Destroy;
end;

procedure TInlayStore.Clear;
begin
  FStore.Clear;
end;

procedure TInlayStore.SetText(const AFileName, AText: string);
begin
  FStore.SetText(AFileName, AText);
end;

function TInlayStore.Missing(const AFileName: string; AFirst, ALast: Integer; out AFrom, ATo: Integer): Boolean;
begin
  Result := FStore.Missing(AFileName, AFirst, ALast, AFrom, ATo);
end;

procedure TInlayStore.Put(const AFileName, AText: string; AFrom, ATo: Integer;
  const AHints: TArray<TAtlasInlayHint>);
begin
  FStore.Put(AFileName, AText, AFrom, ATo, AHints);
end;

function TInlayStore.MethodOnLine(const AFileName: string; ALine: Integer; out ACharacter: Integer): Boolean;
begin
  Result := FStore.MethodOnLine(AFileName, ALine, ACharacter);
end;

function TInlayStore.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  Result := FStore.LineText(AFileName, ALine, AText);
end;

function TInlayStore.StoredLine(const AFileName: string; ALine: Integer; const ATexts: TAtlasInlayTexts;
  out AHints: TAtlasInlayLine): Boolean;
begin
  Result := TAtlasInlayPlan.StoredLine(FStore, AFileName, ALine, ATexts, AHints);
end;

{ TInlayHits }

procedure TInlayHits.Remember(const AHit: TAtlasInlayPillHit);
begin
  FHits.Remember(AHit);
end;

procedure TInlayHits.Clear;
begin
  FHits.Clear;
end;

function TInlayHits.Count: Integer;
begin
  Result := FHits.Count;
end;

function TInlayHits.Find(const AFileName: string; ATopRow: Integer; const APoint: TPoint;
  const AShown: TAtlasInlayHitShownFunc; out AHit: TAtlasInlayPillHit): Boolean;
begin
  Result := FHits.Find(AFileName, ATopRow, APoint, AShown, AHit);
end;

{ TAtlasInlayRules }

function TAtlasInlayRules.IsSource(const AFileName: string): Boolean;
begin
  Result := TAtlasInlayPlan.IsSource(AFileName);
end;

function TAtlasInlayRules.FetchDue(AHasView, AChanged: Boolean; AQuietMs: UInt64; ARetryReached,
  ACodeInFront: Boolean): Boolean;
begin
  Result := TAtlasInlayPlan.FetchDue(AHasView, AChanged, AQuietMs, ARetryReached, ACodeInFront);
end;

procedure TAtlasInlayRules.VisibleLines(ATopRow, ARows: Integer; out AFirst, ALast: Integer);
begin
  TAtlasInlayPlan.VisibleLines(ATopRow, ARows, AFirst, ALast);
end;

function TAtlasInlayRules.KeepShown(var AHints: TAtlasInlayLine; AOn: TAtlasInlayKinds; AEndOn: Boolean;
  const AHidden: TAtlasInlayHiddenFunc): Boolean;
begin
  Result := TAtlasInlayPlan.KeepShown(AHints, AOn, AEndOn, AHidden);
end;

function TAtlasInlayRules.SameLine(const AEditorLine, AStored: string; ATabWidth: Integer): Boolean;
begin
  Result := TAtlasInlayPlan.SameLine(AEditorLine, AStored, ATabWidth);
end;

function TAtlasInlayRules.TailColumn(const AStored: string; ATabWidth: Integer): Integer;
begin
  Result := TAtlasInlayPlan.TailColumn(AStored, ATabWidth);
end;

function TAtlasInlayRules.FontSize(AEditorSize: Integer): Integer;
begin
  Result := TAtlasInlayPlan.FontSize(AEditorSize);
end;

function TAtlasInlayRules.CountsAsClick(ALeft: Boolean; AShift: TShiftState): Boolean;
begin
  Result := TAtlasInlayPlan.CountsAsClick(ALeft, AShift);
end;

function TAtlasInlayRules.HitStillShown(const AHit: TAtlasInlayPillHit; AEndOn, AMethodOn, AMethodStored: Boolean;
  AMethodCharacter: Integer): Boolean;
begin
  Result := TAtlasInlayPlan.HitStillShown(AHit, AEndOn, AMethodOn, AMethodStored, AMethodCharacter);
end;

function TAtlasInlayRules.NewStore: IAtlasInlayHintStore;
begin
  Result := TInlayStore.Create;
end;

function TAtlasInlayRules.NewHits: IAtlasInlayPillHits;
begin
  Result := TInlayHits.Create;
end;

end.
