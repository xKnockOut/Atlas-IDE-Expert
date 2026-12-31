/// <summary>Abblenden inaktiver {$IFDEF}-Zweige (#615) und ungenutzter uses-Einträge (#621) sowie verschiebbare
/// uses-Einträge (#2465): welche Spalten einer Zeile, in welcher Farbe.</summary>
/// <remarks>
/// Ohne VCL und Open Tools API; gezeichnet wird in Atlas.IDE.Editor.Structure.Hosting.Pairs, damit nicht zwei Zeichner
/// denselben Lauf übermalen.
/// - Die Bereiche liefert der Server mit den Diagnosen; ganze Zeilen und Teile von Zeilen ({$IFDEF X} a {$ENDIF}), die
///   Direktiven selbst bleiben normal.
/// - Jede Art hat ihren eigenen Schalter und ihr eigenes Element (#628), über das sie sich je Datei ausblenden lässt;
///   Report meldet es nach dem Zeichnen.
/// - Einstellungen und Tabweite gelten für ein Zeichnen (BeginPaint).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Structure.Hosting.PairsDimming;

interface

uses
  System.Types,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.Problems;

type
  TAtlasPairsDimming = class
  private const
    /// <summary>Anteil der Textfarbe an abgeblendetem Text; der Rest ist Hintergrund.</summary>
    cDimTone = 0.45;
    /// <summary>Anteil der Akzentfarbe an verschiebbaren uses-Einträgen, etwa wie Inlay-Hints.</summary>
    cMovableTint = 0.7;
    /// <summary>Tabweite in diesem Zeichnen noch nicht gesetzt.</summary>
    cNoTabWidth = -1;
  private
    FElements: IAtlasEditorElements;
    FProblems: IAtlasProblemStore;
    FBranches: Boolean;
    FUnusedUses: Boolean;
    FMovableUses: Boolean;
    FTabWidth: Integer;
    /// <summary>Was Inactive zuletzt geliefert hat: inaktive Zweige, ungenutzte uses-Einträge.</summary>
    FBranchesDimmed: Boolean;
    FUsesDimmed: Boolean;
    /// <summary>AElement in AFileName als gezeichnet melden.</summary>
    procedure ReportElement(AElement: TAtlasDrawnElement; const AFileName: string; ALine: Integer; const ARect: TRect;
      ATopRow: Integer);
  public
    /// <summary>AElements: gezeichnete Elemente und Ausblenden (#628); AProblems: Befunde und geprüfter Text der
    /// Dateien.</summary>
    constructor Create(const AElements: IAtlasEditorElements; const AProblems: IAtlasProblemStore);
    /// <summary>Vor jedem Zeichnen: Schalter aus ASettings merken, die Tabweite verwerfen.</summary>
    procedure BeginPaint(const ASettings: TAtlasPluginSettings);
    /// <summary>Fehlt für dieses Zeichnen noch die Tabweite des Puffers (TabWidth)?</summary>
    function NeedsTabWidth: Boolean;
    /// <summary>Abzublendende Spalten der Zeile ALine (0-basiert); nil ohne oder bei ausgeschalteter
    /// Einstellung.</summary>
    function Inactive(const AFileName: string; ALine: Integer): TArray<TAtlasColumnSpan>;
    /// <summary>Spalten verschiebbarer uses-Einträge der Zeile ALine (0-basiert); nil ohne oder bei ausgeschalteter
    /// Einstellung.</summary>
    function Movable(const AFileName: string; ALine: Integer): TArray<TAtlasColumnSpan>;
    /// <summary>True, wenn der Lauf AText im geprüften Text der Zeile ALine ab Spalte AColumn steht. Teile einer Zeile
    /// werden nur dann eingefärbt.</summary>
    function InDiagnosedLine(const AFileName: string; ALine: Integer; const AText: string; AColumn: Integer): Boolean;
    /// <summary>Meldet, was Inactive zuletzt geliefert hat, als in ARect gezeichnet (#628): Zweige und uses-Einträge
    /// getrennt. ATopRow ist die oberste Zeile der Ansicht.</summary>
    procedure Report(const AFileName: string; ALine: Integer; const ARect: TRect; ATopRow: Integer);
    /// <summary>Farbe abgeblendeten Texts zwischen AText und ABack.</summary>
    class function DimColor(AText, ABack: TAtlasColor): TAtlasColor; static;
    /// <summary>Farbe verschiebbarer uses-Einträge zwischen AAccent und AText.</summary>
    class function MovableColor(AAccent, AText: TAtlasColor): TAtlasColor; static;
    /// <summary>Tabweite des Puffers für die Spalten der Diagnosen.</summary>
    property TabWidth: Integer read FTabWidth write FTabWidth;
  end;

implementation

uses
  Atlas.Plugin.Editor.Hide,
  Atlas.Text.Columns;

{ TAtlasPairsDimming }

constructor TAtlasPairsDimming.Create(const AElements: IAtlasEditorElements; const AProblems: IAtlasProblemStore);
begin
  inherited Create;
  FElements := AElements;
  FProblems := AProblems;
  FTabWidth := cNoTabWidth;
end;

procedure TAtlasPairsDimming.BeginPaint(const ASettings: TAtlasPluginSettings);
begin
  FBranches := ASettings.Enabled and ASettings.InactiveDim;
  FUnusedUses := ASettings.Enabled and ASettings.DimUnusedUses;
  FMovableUses := ASettings.Enabled and ASettings.HighlightMovableUses;
  FTabWidth := cNoTabWidth;
end;

function TAtlasPairsDimming.NeedsTabWidth: Boolean;
begin
  Result := (FTabWidth = cNoTabWidth) and (FBranches or FUnusedUses or FMovableUses) and FProblems.Available;
end;

function TAtlasPairsDimming.Inactive(const AFileName: string; ALine: Integer): TArray<TAtlasColumnSpan>;
var
  mEntries: TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  FBranchesDimmed := False;
  FUsesDimmed := False;
  if not FProblems.Available then
  begin
    Exit;
  end;
  if FBranches and (Length(FProblems.Inactive(AFileName)) > 0) and
    not FElements.FileHidden(TAtlasDrawnElement.InactiveDim, AFileName) then
  begin
    Result := FProblems.InactiveSpans(AFileName, ALine, FTabWidth);
    FBranchesDimmed := Length(Result) > 0;
  end;
  if FUnusedUses and (Length(FProblems.UnusedUses(AFileName)) > 0) and
    not FElements.FileHidden(TAtlasDrawnElement.UnusedUses, AFileName) then
  begin
    mEntries := FProblems.UsesSpans(AFileName, ALine, FTabWidth);
    FUsesDimmed := Length(mEntries) > 0;
    Result := Result + mEntries;
  end;
end;

function TAtlasPairsDimming.Movable(const AFileName: string; ALine: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FMovableUses and FProblems.Available and
    not FElements.FileHidden(TAtlasDrawnElement.MovableUses, AFileName) then
  begin
    Result := FProblems.MovableSpans(AFileName, ALine, FTabWidth);
  end;
end;

function TAtlasPairsDimming.InDiagnosedLine(const AFileName: string; ALine: Integer; const AText: string;
  AColumn: Integer): Boolean;
var
  mLine: string;
begin
  Result := FProblems.LineText(AFileName, ALine, mLine) and
    TTextColumns.RunMatches(TTextColumns.DisplayLine(mLine, FTabWidth), AText, AColumn);
end;

procedure TAtlasPairsDimming.ReportElement(AElement: TAtlasDrawnElement; const AFileName: string; ALine: Integer;
  const ARect: TRect; ATopRow: Integer);
begin
  FElements.Painted(TAtlasHideTarget.Create(AElement, AFileName, ALine, ''), ARect, ATopRow, ARect.Height);
end;

procedure TAtlasPairsDimming.Report(const AFileName: string; ALine: Integer; const ARect: TRect; ATopRow: Integer);
begin
  if FBranchesDimmed then
  begin
    ReportElement(TAtlasDrawnElement.InactiveDim, AFileName, ALine, ARect, ATopRow);
  end;
  if FUsesDimmed then
  begin
    ReportElement(TAtlasDrawnElement.UnusedUses, AFileName, ALine, ARect, ATopRow);
  end;
end;

class function TAtlasPairsDimming.DimColor(AText, ABack: TAtlasColor): TAtlasColor;
begin
  Result := TAtlasColorMath.Mix(AText, ABack, cDimTone);
end;

class function TAtlasPairsDimming.MovableColor(AAccent, AText: TAtlasColor): TAtlasColor;
begin
  Result := TAtlasColorMath.Mix(AAccent, AText, cMovableTint);
end;

end.
