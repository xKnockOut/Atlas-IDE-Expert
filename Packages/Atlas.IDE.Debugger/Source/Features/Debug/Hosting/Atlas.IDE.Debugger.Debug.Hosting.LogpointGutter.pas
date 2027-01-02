/// <summary>Logpunkte als Schicht der Rinne.</summary>
/// <remarks>
/// Logpunkte (#583) in der Rinne als Schicht von TAtlasIdeGutterMarks: eine
/// Raute im Akzent an jeder Zeile mit Logpunkt, grau an abgeschalteten; der
/// Tooltip nennt „aus“ und zeigt den Text mit Platzhaltern und die Bedingung. Das Element zum
/// Ausblenden ist die Atlas-Spalte (GutterColumn). Abschaltbar über
/// debug.logpoints; Sicherung über TAtlasFeature.Debugger (#493).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogpointGutter;

interface

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints;

type
  /// <summary>Zeichnet die Raute an Zeilen mit Logpunkt.</summary>
  TAtlasIdeLogpointGutter = class(TAtlasGutterLayer)
  private
    FLogpoints: TAtlasIdeLogpoints;
    /// <summary>Der Logpunkt aus dem letzten MarkAt ist abgeschaltet; PaintIcon folgt unmittelbar.</summary>
    FOff: Boolean;
  protected
    /// <inheritdoc/>
    procedure PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(ALogpoints: TAtlasIdeLogpoints);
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
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  /// <summary>Anteil des Akzents an der Füllung der Raute.</summary>
  cFillShare = 0.85;

{ TAtlasIdeLogpointGutter }

constructor TAtlasIdeLogpointGutter.Create(ALogpoints: TAtlasIdeLogpoints);
begin
  inherited Create;
  FLogpoints := ALogpoints;
end;

function TAtlasIdeLogpointGutter.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Debugger;
end;

function TAtlasIdeLogpointGutter.Element: TAtlasDrawnElement;
begin
  Result := TAtlasDrawnElement.GutterColumn;
end;

function TAtlasIdeLogpointGutter.Wanted: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugLogpoints and FLogpoints.Started;
end;

procedure TAtlasIdeLogpointGutter.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  FLogpoints.Refresh(AOpened);
end;

function TAtlasIdeLogpointGutter.HasMarks(const AFileName: string): Boolean;
begin
  // Haltepunkte ändert auch die IDE (Haltepunktliste); höchstens alle cRefreshMs neu lesen.
  FLogpoints.Refresh(False);
  Result := Length(FLogpoints.Marks(AFileName)) > 0;
end;

function TAtlasIdeLogpointGutter.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mMark: TAtlasIdeLogpointMark;
begin
  Result := FLogpoints.TryMark(AFileName, ALine, mMark);
  FOff := Result and not mMark.Enabled;
end;

procedure TAtlasIdeLogpointGutter.PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
var
  mMiddle: TPoint;
  mColor: TAtlasColor;
begin
  // Raute im Akzent; grau, wenn der Logpunkt aus ist.
  mColor := AColors.Accent;
  if FOff then
  begin
    mColor := AColors.Muted;
  end;
  mMiddle := AIcon.CenterPoint;
  ACanvas.Area(TArray<TPoint>.Create(TPoint.Create(mMiddle.X, AIcon.Top), TPoint.Create(AIcon.Right - 1, mMiddle.Y),
    TPoint.Create(mMiddle.X, AIcon.Bottom - 1), TPoint.Create(AIcon.Left, mMiddle.Y)),
    TAtlasColorMath.Mix(mColor, ABack, cFillShare), mColor);
end;

function TAtlasIdeLogpointGutter.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mMark: TAtlasIdeLogpointMark;
begin
  ATitle := '';
  AText := '';
  Result := FLogpoints.TryMark(AFileName, ALine, mMark);
  if not Result then
  begin
    Exit;
  end;
  ATitle := TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointTipTitle);
  if not mMark.Enabled then
  begin
    ATitle := ATitle + ' (' + TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointTipOff) + ')';
  end;
  AText := mMark.Input.Text;
  if mMark.Input.Condition <> '' then
  begin
    AText := AText + #10 + TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointCondition) + ' ' +
      mMark.Input.Condition;
  end;
end;

end.
