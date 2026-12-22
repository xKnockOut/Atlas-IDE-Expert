/// <summary>Zeilenvergleich in fester Schrift: alte und neue Zeilennummer, Zeichen und Text, Entfallenes und Neues in
/// Farbe.</summary>
/// <remarks>
/// Für „Atlas-Vergleich“ (#2055); die älteren Vergleiche (TAtlasUndoDiffView und die der Module) zeigen Text mit „-“ und
/// „+“ in einem Memo und können darauf umsteigen. Rein die Anzeige: Welche Zeilen dort stehen, rechnet der Aufrufer.
/// Der Eintrag der Liste ist die ganze Zeile mit Nummern, damit auch eine Sprachausgabe sie liest; Tabs stehen darin
/// als Leerzeichen. Kopiert wird ohne Nummern. Gefüllt wird erst mit Fenster.</remarks>
unit Atlas.Vcl.Controls.DiffList;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.ListBox;

type
{$SCOPEDENUMS ON}
  /// <summary>Was mit einer Zeile ist. Gap: hier fehlen unveränderte Zeilen.</summary>
  TAtlasDiffMark = (Same, Removed, Added, Gap);
{$SCOPEDENUMS OFF}

  /// <summary>Zeile des Vergleichs.</summary>
  TAtlasDiffLine = record
    Mark: TAtlasDiffMark;
    /// <summary>Zeile im alten Stand, 1-basiert; 0 ohne.</summary>
    OldNumber: Integer;
    /// <summary>Zeile im neuen Stand, 1-basiert; 0 ohne.</summary>
    NewNumber: Integer;
    Text: string;
    /// <summary>Zeile mit allen Angaben.</summary>
    class function Create(AMark: TAtlasDiffMark; AOldNumber, ANewNumber: Integer; const AText: string): TAtlasDiffLine;
      static;
  end;

  /// <summary>Liste mit einem Zeilenvergleich.</summary>
  TAtlasDiffList = class(TAtlasListBox)
  private
    FLines: TArray<TAtlasDiffLine>;
    /// <summary>Stellen je Zeilennummer.</summary>
    FDigits: Integer;
    FOnOpen: TProc<Integer>;
    /// <summary>Einträge und Rollbreite zu FLines; ohne Fenster nichts.</summary>
    procedure Fill;
    /// <summary>Passt die Zeilenhöhe an die Schrift an.</summary>
    procedure UpdateItemHeight;
    /// <summary>Zeichen vor den Zeichen und dem Text: beide Nummern.</summary>
    function NumberLength: Integer;
    /// <summary>Zeile mit dem Fokus; -1 ohne Auswahl oder Fenster (Windows nennt dann die erste).</summary>
    function Current: Integer;
    /// <summary>Eintrag zu ALine.</summary>
    function ItemText(const ALine: TAtlasDiffLine): string;
  protected
    /// <summary>Füllt die Liste, die ihre Einträge im Fenster hält.</summary>
    procedure CreateWnd; override;
    /// <summary>Schrift geändert: Zeilenhöhe anpassen.</summary>
    procedure CMFontChanged(var AMessage: TMessage); message CM_FONTCHANGED;
    /// <summary>Nummern gedämpft, Entfallenes und Neues in Farbe.</summary>
    procedure DrawItem(AIndex: Integer; ARect: TRect; AState: TOwnerDrawState); override;
    /// <summary>Enter meldet OnOpen, Strg+C kopiert.</summary>
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    /// <summary>Doppelklick meldet OnOpen.</summary>
    procedure DblClick; override;
  public
    /// <summary>Leere Liste in fester Schrift mit Mehrfachauswahl.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>ALines zeigen, von oben und ohne Auswahl; stehen sie schon da, bleibt beides, wie es ist.</summary>
    procedure ShowLines(const ALines: TArray<TAtlasDiffLine>);
    /// <summary>Zeile im neuen Stand zur Zeile mit dem Fokus; bei einer entfallenen die nächste, die es noch gibt. 0
    /// ohne.</summary>
    function NewLine: Integer;
    /// <summary>Fokus auf den nächsten (ADelta 1) bzw. vorigen (-1) Block geänderter Zeilen; False ohne.</summary>
    function Step(ADelta: Integer): Boolean;
    /// <summary>Gewählte Zeilen als Text mit „-“ und „+“, ohne Nummern.</summary>
    function SelectedText: string;
    /// <summary>Kopiert SelectedText in die Zwischenablage.</summary>
    procedure CopySelection;
    /// <summary>Gezeigte Zeilen.</summary>
    property Lines: TArray<TAtlasDiffLine> read FLines;
    /// <summary>Enter oder Doppelklick: Zeile im neuen Stand (NewLine).</summary>
    property OnOpen: TProc<Integer> read FOnOpen write FOnOpen;
  end;

implementation

uses
  System.Types,
  System.Math,
  Vcl.Clipbrd,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

const
  cFontName = 'Consolas';
  /// <summary>Zeichen je Art.</summary>
  cMarks: array[TAtlasDiffMark] of string = (' ', '-', '+', '…');
  /// <summary>Tabulatoren zählen wie im Editor der IDE zwei Zeichen.</summary>
  cTab = '  ';
  /// <summary>Abstand links und über dem Text, Pixel bei 96 dpi.</summary>
  cIndent = 4;
  cRowGap = 2;

/// <summary>ANumber rechtsbündig in ADigits Stellen; 0 bleibt leer.</summary>
function NumberText(ANumber, ADigits: Integer): string;
begin
  Result := '';
  if ANumber > 0 then
  begin
    Result := IntToStr(ANumber);
  end;
  Result := Result.PadLeft(ADigits);
end;

/// <summary>Ist ALine neu oder entfallen?</summary>
function IsChange(const ALine: TAtlasDiffLine): Boolean;
begin
  Result := ALine.Mark in [TAtlasDiffMark.Removed, TAtlasDiffMark.Added];
end;

/// <summary>Sind ALeft und ARight dieselben Zeilen?</summary>
function SameLines(const ALeft, ARight: TArray<TAtlasDiffLine>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft)) do
  begin
    Result := (ALeft[mIndex].Mark = ARight[mIndex].Mark) and (ALeft[mIndex].OldNumber = ARight[mIndex].OldNumber) and
      (ALeft[mIndex].NewNumber = ARight[mIndex].NewNumber) and (ALeft[mIndex].Text = ARight[mIndex].Text);
    Inc(mIndex);
  end;
end;

{ TAtlasDiffLine }

class function TAtlasDiffLine.Create(AMark: TAtlasDiffMark; AOldNumber, ANewNumber: Integer;
  const AText: string): TAtlasDiffLine;
begin
  Result.Mark := AMark;
  Result.OldNumber := AOldNumber;
  Result.NewNumber := ANewNumber;
  Result.Text := AText;
end;

{ TAtlasDiffList }

constructor TAtlasDiffList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Style := lbOwnerDrawFixed;
  MultiSelect := True;
  Font.Name := cFontName;
  UpdateItemHeight;
end;

procedure TAtlasDiffList.UpdateItemHeight;
begin
  ItemHeight := FontCell.cy + cRowGap;
end;

procedure TAtlasDiffList.CMFontChanged(var AMessage: TMessage);
begin
  inherited;
  UpdateItemHeight;
end;

procedure TAtlasDiffList.CreateWnd;
begin
  inherited CreateWnd;
  Fill;
end;

function TAtlasDiffList.NumberLength: Integer;
begin
  Result := FDigits + 1 + FDigits + 1;
end;

function TAtlasDiffList.ItemText(const ALine: TAtlasDiffLine): string;
begin
  Result := NumberText(ALine.OldNumber, FDigits) + ' ' + NumberText(ALine.NewNumber, FDigits) + ' ' +
    cMarks[ALine.Mark] + ' ' + ALine.Text.Replace(#9, cTab);
end;

procedure TAtlasDiffList.ShowLines(const ALines: TArray<TAtlasDiffLine>);
var
  mLine: TAtlasDiffLine;
  mHighest: Integer;
begin
  if SameLines(ALines, FLines) then
  begin
    Exit;
  end;
  FLines := ALines;
  mHighest := 0;
  for mLine in FLines do
  begin
    mHighest := Max(mHighest, Max(mLine.OldNumber, mLine.NewNumber));
  end;
  FDigits := Length(IntToStr(mHighest));
  Fill;
end;

procedure TAtlasDiffList.Fill;
var
  mTexts: TStringList;
  mLine: TAtlasDiffLine;
  mWidest: Integer;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  mWidest := 0;
  mTexts := TStringList.Create;
  try
    for mLine in FLines do
    begin
      mTexts.Add(ItemText(mLine));
      mWidest := Max(mWidest, Length(mTexts[mTexts.Count - 1]));
    end;
    Items.Assign(mTexts);
  finally
    mTexts.Free;
  end;
  ScrollWidth := (mWidest + 1) * FontCell.cx + ScaleValue(cIndent);
end;

procedure TAtlasDiffList.DrawItem(AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
var
  mSelected: Boolean;
  mNumbers: string;
  mLeft: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FLines)) then
  begin
    Exit;
  end;
  mSelected := odSelected in AState;
  Canvas.Font := Font;
  TAtlasUiTheme.RowColors(Canvas, Self, mSelected, True);
  Canvas.FillRect(ARect);
  mLeft := ARect.Left + ScaleValue(cIndent);
  mNumbers := Copy(Items[AIndex], 1, NumberLength);
  Canvas.TextOut(mLeft, ARect.Top + 1, mNumbers);
  TAtlasUiTheme.RowColors(Canvas, Self, mSelected, FLines[AIndex].Mark = TAtlasDiffMark.Gap);
  if not mSelected and (FLines[AIndex].Mark = TAtlasDiffMark.Removed) then
  begin
    Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end
  else if not mSelected and (FLines[AIndex].Mark = TAtlasDiffMark.Added) then
  begin
    Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
  end;
  Canvas.TextOut(mLeft + Canvas.TextWidth(mNumbers), ARect.Top + 1, Copy(Items[AIndex], NumberLength + 1, MaxInt));
end;

function TAtlasDiffList.Current: Integer;
begin
  Result := -1;
  if HandleAllocated and (SelCount > 0) then
  begin
    Result := ItemIndex;
  end;
end;

function TAtlasDiffList.NewLine: Integer;
var
  mIndex, mCurrent: Integer;
begin
  Result := 0;
  mCurrent := Current;
  if mCurrent < 0 then
  begin
    Exit;
  end;
  for mIndex := mCurrent to High(FLines) do
  begin
    if (Result = 0) and (FLines[mIndex].NewNumber > 0) then
    begin
      Result := FLines[mIndex].NewNumber;
    end;
  end;
  for mIndex := mCurrent downto 0 do
  begin
    if (Result = 0) and (FLines[mIndex].NewNumber > 0) then
    begin
      Result := FLines[mIndex].NewNumber;
    end;
  end;
end;

function TAtlasDiffList.Step(ADelta: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if not HandleAllocated then
  begin
    Exit;
  end;
  mIndex := Current + ADelta;
  while not Result and (mIndex >= 0) and (mIndex <= High(FLines)) do
  begin
    // Anfang eines Blocks: geändert, die Zeile davor nicht.
    Result := IsChange(FLines[mIndex]) and ((mIndex = 0) or not IsChange(FLines[mIndex - 1]));
    if not Result then
    begin
      Inc(mIndex, ADelta);
    end;
  end;
  if Result then
  begin
    ClearSelection;
    ItemIndex := mIndex;
    Selected[mIndex] := True;
  end;
end;

function TAtlasDiffList.SelectedText: string;
var
  mIndex: Integer;
begin
  Result := '';
  if not HandleAllocated then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FLines) do
  begin
    if Selected[mIndex] then
    begin
      Result := Result + cMarks[FLines[mIndex].Mark] + ' ' + FLines[mIndex].Text + sLineBreak;
    end;
  end;
end;

procedure TAtlasDiffList.CopySelection;
var
  mText: string;
begin
  mText := SelectedText;
  if mText <> '' then
  begin
    Clipboard.AsText := mText;
  end;
end;

procedure TAtlasDiffList.DblClick;
begin
  inherited DblClick;
  if Assigned(FOnOpen) and (NewLine > 0) then
  begin
    FOnOpen(NewLine);
  end;
end;

procedure TAtlasDiffList.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited KeyDown(AKey, AShift);
  TAtlasControls.OpenOrCopyKey(AKey, AShift,
    procedure
    begin
      if Assigned(FOnOpen) and (NewLine > 0) then
      begin
        FOnOpen(NewLine);
      end;
    end,
    procedure
    begin
      CopySelection;
    end);
end;

end.
