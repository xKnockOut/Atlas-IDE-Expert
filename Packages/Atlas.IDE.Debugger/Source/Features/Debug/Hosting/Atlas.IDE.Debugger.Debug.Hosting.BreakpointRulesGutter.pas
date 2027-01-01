/// <summary>Haltepunkte mit Aufrufer-Bedingung als Schicht der Rinne.</summary>
/// <remarks>
/// Haltepunkte mit Aufrufer-Bedingung (#2548) in der Rinne als Schicht von
/// TAtlasIdeGutterMarks: ein Haken nach rechts („↳“) im Akzent an jeder Zeile,
/// deren Haltepunkt-Regel einen Aufrufer nennt. Der Tooltip nennt den
/// Aufrufer. Das Element zum Ausblenden ist die Atlas-Spalte (GutterColumn).
/// Abschaltbar über debug.breakpointRules; Sicherung über
/// TAtlasFeature.Debugger (#493).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesGutter;

interface

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules;

type
  /// <summary>Zeichnet den Haken an Zeilen, deren Regel einen Aufrufer nennt.</summary>
  TAtlasIdeBreakpointRulesGutter = class(TAtlasGutterLayer)
  private
    FBreakpointRules: TAtlasIdeBreakpointRules;
  protected
    /// <inheritdoc/>
    procedure PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(ABreakpointRules: TAtlasIdeBreakpointRules);
    /// <inheritdoc/>
    function Feature: TAtlasFeature; override;
    /// <inheritdoc/>
    function Element: TAtlasDrawnElement; override;
    /// <inheritdoc/>
    function Wanted: Boolean; override;
    /// <inheritdoc/>
    procedure Track(const AFileName, AText: string; AOpened: Boolean); override;
    /// <inheritdoc/>
    function HasMarks(const AFileName: string): Boolean; override;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; override;
    /// <inheritdoc/>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; override;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts;

const
  /// <summary>Der Haken teilt das Symbol in Viertel: senkrechter Strich bei einem Viertel, waagrechter bei drei
  /// Vierteln, Pfeilspitze ein Viertel hoch.</summary>
  cQuarters = 4;
  cBottomQuarters = 3;

{ TAtlasIdeBreakpointRulesGutter }

constructor TAtlasIdeBreakpointRulesGutter.Create(ABreakpointRules: TAtlasIdeBreakpointRules);
begin
  inherited Create;
  FBreakpointRules := ABreakpointRules;
end;

function TAtlasIdeBreakpointRulesGutter.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Debugger;
end;

function TAtlasIdeBreakpointRulesGutter.Element: TAtlasDrawnElement;
begin
  Result := TAtlasDrawnElement.GutterColumn;
end;

function TAtlasIdeBreakpointRulesGutter.Wanted: Boolean;
begin
  Result := FBreakpointRules.Enabled;
end;

procedure TAtlasIdeBreakpointRulesGutter.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  // Die Regeln liegen im Speicher; nichts nachzulesen.
end;

function TAtlasIdeBreakpointRulesGutter.HasMarks(const AFileName: string): Boolean;
begin
  Result := FBreakpointRules.HasCallers(AFileName);
end;

function TAtlasIdeBreakpointRulesGutter.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mRule: TAtlasBreakpointRule;
begin
  Result := FBreakpointRules.RuleAt(AFileName, ALine, mRule) and mRule.HasCaller;
end;

procedure TAtlasIdeBreakpointRulesGutter.PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
var
  mLeft, mBottom, mRight, mHead: Integer;
begin
  // Haken: senkrecht nach unten, dann nach rechts mit Pfeilspitze.
  mLeft := AIcon.Left + AIcon.Width div cQuarters;
  mBottom := AIcon.Top + (AIcon.Height * cBottomQuarters) div cQuarters;
  mRight := AIcon.Right - 1;
  mHead := AIcon.Height div cQuarters;
  ACanvas.Lines(TArray<TPoint>.Create(TPoint.Create(mLeft, AIcon.Top), TPoint.Create(mLeft, mBottom),
    TPoint.Create(mRight - mHead, mBottom)), AColors.Accent);
  ACanvas.Area(TArray<TPoint>.Create(TPoint.Create(mRight - mHead, mBottom - mHead), TPoint.Create(mRight, mBottom),
    TPoint.Create(mRight - mHead, mBottom + mHead)), AColors.Accent, AColors.Accent);
end;

function TAtlasIdeBreakpointRulesGutter.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mRule: TAtlasBreakpointRule;
begin
  ATitle := '';
  AText := '';
  Result := FBreakpointRules.RuleAt(AFileName, ALine, mRule) and mRule.HasCaller;
  if not Result then
  begin
    Exit;
  end;
  ATitle := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointRulesCallerTipTitle);
  if mRule.CallerDirect then
  begin
    AText := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesCallerTipDirect, [mRule.Caller]);
  end
  else
  begin
    AText := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesCallerTip, [mRule.Caller]);
  end;
end;

end.
