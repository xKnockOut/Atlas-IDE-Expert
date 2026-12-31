/// <summary>Kasten „Gibt es schon?“ des Dialogs „Issue anlegen“: ähnliche Issues mit „Öffnen“ und „Stattdessen
/// kommentieren“.</summary>
/// <remarks>
/// Kasten unter dem Titel (#3805): Überschrift, je Treffer eine Zeile aus Kennung und Titel, Zustand und Alter und
/// zwei Knöpfen, darunter der Hinweis, dass „Anlegen“ möglich bleibt. Erledigte Issues sind gedämpft und heißen
/// „erledigt“, wie auch immer ihr Zustand im Tracker heißt. Ohne Treffer 0 hoch.
/// Reine VCL: Wer Treffer hat, ruft Accept, setzt die Höhe auf NeededHeight und ruft dann Rebuild; gesucht wird
/// hinter IAtlasNewIssueSimilar.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueSimilar;

interface

uses
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueRows;

type
  /// <summary>„Öffnen“ zu AIssue; ABrowser bei Strg+Klick.</summary>
  TAtlasNewIssueSimilarOpenEvent = procedure(const AIssue: TAtlasNewIssueSimilar; ABrowser: Boolean) of object;
  /// <summary>„Stattdessen kommentieren“ zu AIssue.</summary>
  TAtlasNewIssueSimilarCommentEvent = procedure(const AIssue: TAtlasNewIssueSimilar) of object;

  /// <summary>Der Kasten „Gibt es schon?“.</summary>
  TAtlasNewIssueSimilarRow = class(TAtlasNewIssueLineRow)
  private
    FIssues: TArray<TAtlasNewIssueSimilar>;
    FCanComment: Boolean;
    FLines: TArray<TLabel>;
    FStates: TArray<TLabel>;
    FOpenButtons: TArray<TButton>;
    FCommentButtons: TArray<TButton>;
    FOnOpen: TAtlasNewIssueSimilarOpenEvent;
    FOnComment: TAtlasNewIssueSimilarCommentEvent;
    /// <summary>„Öffnen“ gedrückt; mit Strg im Browser.</summary>
    procedure OpenClick(Sender: TObject);
    /// <summary>„Stattdessen kommentieren“ gedrückt.</summary>
    procedure CommentClick(Sender: TObject);
    /// <summary>Oberkante der Zeile AIndex.</summary>
    function LineTop(AIndex: Integer): Integer;
    /// <summary>Knöpfe zum Issue AIndex bis ARight anlegen; Ergebnis ist das rechte Ende für den Text davor.
    /// </summary>
    function AddButtons(AIndex, ARight: Integer): Integer;
    /// <summary>Titel und Zustand zum Issue AIndex von ALeft bis ARight; ATexts nennt Zustand und Alter je Issue.
    /// </summary>
    procedure AddTexts(AIndex, ALeft, ARight: Integer; const ATexts: TArray<string>);
    /// <summary>Breite der Spalte für ATexts: so viel wie der längste braucht, höchstens die Hälfte von ASpace.
    /// </summary>
    function StateWidth(const ATexts: TArray<string>; ASpace: Integer): Integer;
  protected
    procedure Paint; override;
  public
    destructor Destroy; override;
    /// <summary>Treffer AIssues übernehmen, ACanComment: mit „Stattdessen kommentieren“. True, wenn sich der Kasten
    /// ändert; dann erst die Höhe (NeededHeight) setzen und danach Rebuild.</summary>
    function Accept(const AIssues: TArray<TAtlasNewIssueSimilar>; ACanComment: Boolean): Boolean;
    /// <summary>Kasten aus den übernommenen Treffern bauen; ANowUtc für das Alter.</summary>
    procedure Rebuild(ANowUtc: TDateTime);
    /// <summary>Höhe für die übernommenen Treffer; 0 ohne.</summary>
    function NeededHeight: Integer;
    /// <summary>Zustand und Alter zu AIssue: „open · vor 3 Tagen“ bzw. „erledigt · vor 3 Monaten“; Unbekanntes
    /// fehlt.</summary>
    class function StatusText(const AIssue: TAtlasNewIssueSimilar; ANowUtc: TDateTime): string; static;
    /// <summary>Kennung und Titel, je Treffer einer.</summary>
    property Lines: TArray<TLabel> read FLines;
    /// <summary>Zustand und Alter, je Treffer einer.</summary>
    property States: TArray<TLabel> read FStates;
    /// <summary>Knöpfe „Öffnen“, je Treffer einer.</summary>
    property OpenButtons: TArray<TButton> read FOpenButtons;
    /// <summary>Knöpfe „Stattdessen kommentieren“, je Treffer einer; leer, wo Kommentare nicht möglich sind.</summary>
    property CommentButtons: TArray<TButton> read FCommentButtons;
    /// <summary>„Öffnen“ gedrückt.</summary>
    property OnOpen: TAtlasNewIssueSimilarOpenEvent read FOnOpen write FOnOpen;
    /// <summary>„Stattdessen kommentieren“ gedrückt.</summary>
    property OnComment: TAtlasNewIssueSimilarCommentEvent read FOnComment write FOnComment;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Math,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Luft über der Überschrift und unter dem Hinweis.</summary>
  cEdge = 6;
  /// <summary>Höhe der Überschrift und des Hinweises darunter.</summary>
  cTextHeight = 22;
  cCornerRadius = 6;

{ TAtlasNewIssueSimilarRow }

destructor TAtlasNewIssueSimilarRow.Destroy;
begin
  FIssues := nil;
  FLines := nil;
  FStates := nil;
  FOpenButtons := nil;
  FCommentButtons := nil;
  inherited Destroy;
end;

procedure TAtlasNewIssueSimilarRow.Paint;
var
  mRadius: Integer;
begin
  inherited Paint;
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := TAtlasUiTheme.SystemColor(Self, clBtnShadow);
  mRadius := ScaleValue(cCornerRadius);
  Canvas.RoundRect(ScaleValue(cGap), 0, Width - ScaleValue(cGap), Height, mRadius, mRadius);
end;

procedure TAtlasNewIssueSimilarRow.OpenClick(Sender: TObject);
begin
  if Assigned(FOnOpen) then
  begin
    FOnOpen(FIssues[(Sender as TButton).Tag], GetKeyState(VK_CONTROL) < 0);
  end;
end;

procedure TAtlasNewIssueSimilarRow.CommentClick(Sender: TObject);
begin
  if Assigned(FOnComment) then
  begin
    FOnComment(FIssues[(Sender as TButton).Tag]);
  end;
end;

function TAtlasNewIssueSimilarRow.Accept(const AIssues: TArray<TAtlasNewIssueSimilar>; ACanComment: Boolean): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(AIssues) <> Length(FIssues)) or ((Length(AIssues) > 0) and (ACanComment <> FCanComment));
  for mIndex := 0 to Min(High(AIssues), High(FIssues)) do
  begin
    Result := Result or not AIssues[mIndex].SameAs(FIssues[mIndex]);
  end;
  FIssues := Copy(AIssues);
  FCanComment := ACanComment;
end;

function TAtlasNewIssueSimilarRow.NeededHeight: Integer;
begin
  Result := 0;
  if Length(FIssues) > 0 then
  begin
    Result := ScaleValue(2 * cEdge + 2 * cTextHeight + Integer(Length(FIssues)) * cLineHeight);
  end;
end;

class function TAtlasNewIssueSimilarRow.StatusText(const AIssue: TAtlasNewIssueSimilar; ANowUtc: TDateTime): string;
begin
  Result := AIssue.State;
  if AIssue.Resolved then
  begin
    Result := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SimilarResolved);
  end;
  if AIssue.Created = 0 then
  begin
    Exit;
  end;
  if Result <> '' then
  begin
    Result := Result + ' · ';
  end;
  Result := Result + TAtlasIssueTip.AgeText(AIssue.Created, ANowUtc);
end;

function TAtlasNewIssueSimilarRow.LineTop(AIndex: Integer): Integer;
begin
  Result := ScaleValue(cEdge + cTextHeight + AIndex * cLineHeight);
end;

function TAtlasNewIssueSimilarRow.AddButtons(AIndex, ARight: Integer): Integer;
var
  mOpen, mComment: TButton;
begin
  Result := ARight;
  mComment := nil;
  if FCanComment then
  begin
    mComment := AddLineButton(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SimilarComment), LineTop(AIndex),
      Result, AIndex, CommentClick);
    mComment.Hint := TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.SimilarCommentHint, [FIssues[AIndex].Key]);
    mComment.ShowHint := True;
    FCommentButtons[AIndex] := mComment;
    Result := mComment.Left - ScaleValue(cGap);
  end;
  mOpen := AddLineButton(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SimilarOpen), LineTop(AIndex), Result,
    AIndex, OpenClick);
  FOpenButtons[AIndex] := mOpen;
  Result := mOpen.Left - ScaleValue(cGap);
  if mComment <> nil then
  begin
    // Kommentare brauchen die Vorschau; nur mit ihr öffnet der Klick sie und Strg+Klick den Browser.
    mOpen.Hint := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesHintKeyPreview);
    mOpen.ShowHint := True;
    // Von rechts nach links gebaut, mit Tab von links nach rechts erreicht.
    mOpen.TabOrder := mComment.TabOrder;
  end;
end;

function TAtlasNewIssueSimilarRow.StateWidth(const ATexts: TArray<string>; ASpace: Integer): Integer;
var
  mText: string;
begin
  Result := 0;
  for mText in ATexts do
  begin
    Result := Max(Result, TAtlasDialog.TextWidth(Font, mText));
  end;
  Result := Min(Result, Max(0, ASpace div 2));
end;

procedure TAtlasNewIssueSimilarRow.AddTexts(AIndex, ALeft, ARight: Integer; const ATexts: TArray<string>);
var
  mWidth: Integer;
  mState: TLabel;
begin
  mWidth := StateWidth(ATexts, ARight - ALeft - ScaleValue(cGap));
  mState := AddLineText(ATexts[AIndex], LineTop(AIndex), ARight - mWidth, ARight);
  mState.Alignment := taRightJustify;
  mState.Anchors := [akTop, akRight];
  TAtlasUiTheme.UseFontColor(mState, TColor(TAtlasUiTheme.Colors.Muted));
  FStates[AIndex] := mState;
  FLines[AIndex] := AddLineText(Trim(FIssues[AIndex].Key + ' ' + FIssues[AIndex].Title), LineTop(AIndex), ALeft,
    ARight - mWidth - ScaleValue(cGap));
  FLines[AIndex].Hint := FIssues[AIndex].Text;
  if FIssues[AIndex].Resolved then
  begin
    TAtlasUiTheme.UseFontColor(FLines[AIndex], TColor(TAtlasUiTheme.Colors.Muted));
  end;
end;

procedure TAtlasNewIssueSimilarRow.Rebuild(ANowUtc: TDateTime);
var
  mIndex, mLeft, mRight: Integer;
  mTexts: TArray<string>;
begin
  ClearLines;
  FLines := nil;
  FStates := nil;
  FOpenButtons := nil;
  FCommentButtons := nil;
  if Length(FIssues) = 0 then
  begin
    Exit;
  end;
  SetLength(FLines, Length(FIssues));
  SetLength(FStates, Length(FIssues));
  SetLength(FOpenButtons, Length(FIssues));
  if FCanComment then
  begin
    SetLength(FCommentButtons, Length(FIssues));
  end;
  mTexts := nil;
  SetLength(mTexts, Length(FIssues));
  for mIndex := 0 to High(FIssues) do
  begin
    mTexts[mIndex] := StatusText(FIssues[mIndex], ANowUtc);
  end;
  mLeft := ScaleValue(2 * cGap);
  AddCaption(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueSimilar), mLeft, ScaleValue(cEdge));
  for mIndex := 0 to High(FIssues) do
  begin
    mRight := AddButtons(mIndex, Width - mLeft);
    AddTexts(mIndex, mLeft, mRight, mTexts);
  end;
  TAtlasUiTheme.UseFontColor(AddCaption(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SimilarNote), mLeft,
    LineTop(Length(FIssues))), TColor(TAtlasUiTheme.Colors.Muted));
end;

end.
