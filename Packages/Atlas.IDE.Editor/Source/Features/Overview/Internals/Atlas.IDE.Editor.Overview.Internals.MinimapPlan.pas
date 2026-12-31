/// <summary>Rechnet für die Minimap: Strecken je Wort, Überschriften und die Routine am Cursor.</summary>
/// <remarks>
/// Minimap neben der Scrollleiste (#873):
/// - Runs zerlegt die Zeilen nach der Syntaxfärbung in Strecken je Wort, mit
///   ausgeklappten Tabulatoren und bis zur höchsten Spalte.
/// - Headings wählt aus der Gliederung (#395) die Namen für die Überschriften.
/// - MethodAt findet die innerste Routine am Cursor.
/// Zeilen sind 0-basiert.</remarks>
unit Atlas.IDE.Editor.Overview.Internals.MinimapPlan;

interface

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan;

type
  /// <summary>Rechnung der Minimap ohne Zustand; siehe IAtlasMinimapPlan.</summary>
  TAtlasMinimapPlan = class
  public
    /// <summary>Strecken je Zeile von ALines bis AMaxColumn, Tabulatoren ATabWidth breit.</summary>
    class function Runs(const ALines: TArray<string>; AMaxColumn, ATabWidth: Integer): TAtlasMinimapLines; static;
    /// <summary>Überschriften aus der Gliederung, aufsteigend nach Anfangszeile (stabil).</summary>
    class function Headings(const ANodes: TAtlasOutlineNodes): TAtlasMinimapHeadings; static;
    /// <summary>Innerste Routine, die ALine enthält; False ohne.</summary>
    class function MethodAt(const ANodes: TAtlasOutlineNodes; ALine: Integer;
      out AStartLine, AEndLine: Integer): Boolean; static;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Syntax;

const
  /// <summary>Art der Strecke zur Art des Tokens.</summary>
  cRunKinds: array[TAtlasTokenKind] of TAtlasMinimapRunKind = (TAtlasMinimapRunKind.Plain,
    TAtlasMinimapRunKind.Keyword, TAtlasMinimapRunKind.StringLiteral, TAtlasMinimapRunKind.Comment,
    TAtlasMinimapRunKind.Number);
  cKindClass = 5;
  cKindMethod = 6;
  cKindConstructor = 9;
  cKindInterface = 11;
  cKindFunction = 12;
  cKindObject = 19;
  cKindStruct = 23;

function IsRoutine(AKind: Integer): Boolean;
begin
  Result := (AKind = cKindMethod) or (AKind = cKindConstructor) or (AKind = cKindFunction);
end;

function IsHeaderType(AKind: Integer): Boolean;
begin
  Result := (AKind = cKindClass) or (AKind = cKindInterface) or (AKind = cKindObject) or (AKind = cKindStruct);
end;

type
  /// <summary>Sammelt die Strecken der Wörter einer Zeile, Spalte für Spalte.</summary>
  TRunBuilder = record
  private
    FRuns: TAtlasMinimapLine;
    FRun: TAtlasMinimapRun;
    FInWord: Boolean;
    FColumn: Integer;
    FMaxColumn: Integer;
    FTabWidth: Integer;
  public
    procedure Init(AMaxColumn, ATabWidth: Integer);
    /// <summary>Offenes Wort an der aktuellen Spalte beenden.</summary>
    procedure Close;
    /// <summary>Ein Zeichen des Tokens der Art AKind.</summary>
    procedure Add(AChar: Char; AKind: TAtlasMinimapRunKind);
    function Full: Boolean;
    property Runs: TAtlasMinimapLine read FRuns;
  end;

{ TRunBuilder }

procedure TRunBuilder.Init(AMaxColumn, ATabWidth: Integer);
begin
  FRuns := nil;
  FInWord := False;
  FColumn := 0;
  FMaxColumn := AMaxColumn;
  FTabWidth := Max(1, ATabWidth);
end;

procedure TRunBuilder.Close;
begin
  if FInWord then
  begin
    FInWord := False;
    FRun.Stop := Min(FColumn, FMaxColumn);
    if FRun.Stop > FRun.Start then
    begin
      FRuns := FRuns + [FRun];
    end;
  end;
end;

procedure TRunBuilder.Add(AChar: Char; AKind: TAtlasMinimapRunKind);
begin
  if AChar = #9 then
  begin
    Close;
    FColumn := (FColumn div FTabWidth + 1) * FTabWidth;
  end
  else if AChar = ' ' then
  begin
    Close;
    Inc(FColumn);
  end
  else
  begin
    if not FInWord then
    begin
      FInWord := True;
      FRun.Start := FColumn;
      FRun.Kind := AKind;
    end;
    Inc(FColumn);
  end;
end;

function TRunBuilder.Full: Boolean;
begin
  Result := FColumn >= FMaxColumn;
end;

/// <summary>Strecken einer Zeile zu ihren Tokens.</summary>
function LineRuns(const ALine: string; const ATokens: TAtlasTokens;
  AMaxColumn, ATabWidth: Integer): TAtlasMinimapLine;
var
  mBuilder: TRunBuilder;
  mTokenIndex, mIndex, mStop: Integer;
begin
  mBuilder := Default(TRunBuilder);
  mBuilder.Init(AMaxColumn, ATabWidth);
  mTokenIndex := 0;
  while (mTokenIndex <= High(ATokens)) and not mBuilder.Full do
  begin
    mBuilder.Close;
    mIndex := Max(0, ATokens[mTokenIndex].Start);
    mStop := Min(ATokens[mTokenIndex].Stop, Length(ALine));
    while (mIndex < mStop) and not mBuilder.Full do
    begin
      mBuilder.Add(ALine[mIndex + 1], cRunKinds[ATokens[mTokenIndex].Kind]);
      Inc(mIndex);
    end;
    Inc(mTokenIndex);
  end;
  mBuilder.Close;
  Result := mBuilder.Runs;
end;

/// <summary>Knoten mit Überschrift: Typen und Routinen außerhalb von Typen (Rümpfe im implementation-Teil und
/// globale Routinen).</summary>
function HasHeader(const ANode: TAtlasOutlineNode): Boolean;
begin
  Result := not ANode.InBody and (ANode.Name <> '') and
    (((ANode.Category = TAtlasOutlineCategory.TypeDecl) and IsHeaderType(ANode.Kind)) or
    ((ANode.Category = TAtlasOutlineCategory.Routine) and IsRoutine(ANode.Kind)));
end;

/// <summary>Knoten mit Überschrift, aufsteigend nach Anfangszeile (stabil).</summary>
function HeaderOrder(const ANodes: TAtlasOutlineNodes): TArray<Integer>;
var
  mIndex, mPosition, mMoved: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ANodes) do
  begin
    if HasHeader(ANodes[mIndex]) then
    begin
      Result := Result + [mIndex];
      mPosition := High(Result);
      while (mPosition > 0) and (ANodes[Result[mPosition - 1]].StartLine > ANodes[mIndex].StartLine) do
      begin
        mMoved := Result[mPosition - 1];
        Result[mPosition - 1] := Result[mPosition];
        Result[mPosition] := mMoved;
        Dec(mPosition);
      end;
    end;
  end;
end;

{ TAtlasMinimapPlan }

class function TAtlasMinimapPlan.Runs(const ALines: TArray<string>; AMaxColumn, ATabWidth: Integer):
  TAtlasMinimapLines;
var
  mTokens: TArray<TAtlasTokens>;
  mIndex: Integer;
begin
  mTokens := TAtlasSyntax.LineTokens(ALines);
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := LineRuns(ALines[mIndex], mTokens[mIndex], AMaxColumn, ATabWidth);
  end;
end;

class function TAtlasMinimapPlan.Headings(const ANodes: TAtlasOutlineNodes): TAtlasMinimapHeadings;
var
  mOrder: TArray<Integer>;
  mIndex: Integer;
begin
  mOrder := HeaderOrder(ANodes);
  Result := nil;
  SetLength(Result, Length(mOrder));
  for mIndex := 0 to High(mOrder) do
  begin
    Result[mIndex].Line := ANodes[mOrder[mIndex]].StartLine;
    Result[mIndex].Text := ANodes[mOrder[mIndex]].Name;
    Result[mIndex].IsType := ANodes[mOrder[mIndex]].Category = TAtlasOutlineCategory.TypeDecl;
  end;
end;

class function TAtlasMinimapPlan.MethodAt(const ANodes: TAtlasOutlineNodes; ALine: Integer;
  out AStartLine, AEndLine: Integer): Boolean;
var
  mIndex, mBest: Integer;
begin
  AStartLine := -1;
  AEndLine := -1;
  mBest := -1;
  for mIndex := 0 to High(ANodes) do
  begin
    if IsRoutine(ANodes[mIndex].Kind) and (ANodes[mIndex].Category <> TAtlasOutlineCategory.Method) and
      (ANodes[mIndex].StartLine <= ALine) and (ALine <= ANodes[mIndex].EndLine) then
    begin
      // Die innerste gewinnt: späterer Anfang bzw. bei gleichem Anfang das kürzere Ende.
      if (mBest < 0) or (ANodes[mIndex].StartLine > ANodes[mBest].StartLine) or
        ((ANodes[mIndex].StartLine = ANodes[mBest].StartLine) and (ANodes[mIndex].EndLine < ANodes[mBest].EndLine)) then
      begin
        mBest := mIndex;
      end;
    end;
  end;
  Result := mBest >= 0;
  if Result then
  begin
    AStartLine := ANodes[mBest].StartLine;
    AEndLine := ANodes[mBest].EndLine;
  end;
end;

end.
