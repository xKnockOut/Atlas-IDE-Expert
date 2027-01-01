/// <summary>Bereich „Hilfe und Rückmeldung“: Knöpfe für Doku, Tastenkürzel, Problem melden und Unterstützen.</summary>
/// <remarks>
/// Bereich „Hilfe und Rückmeldung“ der Willkommensseite (#766), ohne Open
/// Tools API:
///   [Atlas-Doku] [Tastenkürzel] [Problem melden …] [Atlas unterstützen ♥]
///   Nichts wird automatisch gesendet.
/// Ein schmaler Bereich mit vier Knöpfen, bei zu wenig Breite in weiteren
/// Reihen. „Tastenkürzel“ ist ausgegraut, wenn die Übersicht aus #520
/// abgeschaltet ist (keys.overview). Aktionen kommen über IAtlasHelpSource
/// aus der IDE-Schicht; Klicks rufen die Quelle über die Nachrichtenschleife
/// auf, damit ein modaler Dialog nicht im Klick des Knopfs läuft.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Help;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type

  TAtlasWelcomeHelpFrame = class(TAtlasWelcomeSectionFrame)
  public const
    cIndent = 8;
    cGap = 8;
    cButtonHeight = 24;
    cButtonPadding = 16;
  private
    FRules: IAtlasWelcomeHeaderRules;
    FSource: IAtlasHelpSource;
    FButtons: array[TAtlasHelpButton] of TButton;
    FNote: TLabel;
    FContentHeight: Integer;
    FArranging: Boolean;
    /// <summary>Setzt die Quelle der Aktionen und füllt den Bereich neu.</summary>
    procedure SetSource(const AValue: IAtlasHelpSource);
    /// <summary>Verteilt die Knöpfe nach der Breite auf eine oder mehrere Reihen.</summary>
    procedure Arrange;
    /// <summary>Größe geändert: neu anordnen.</summary>
    procedure BodyResize(Sender: TObject);
    /// <summary>Klick auf einen der Knöpfe.</summary>
    procedure ButtonClick(Sender: TObject);
  protected
    function BodyHeight: Integer; override;
  public
    /// <summary>Leerer Bereich; die Ansicht entscheidet und formatiert nach ARules.</summary>
    constructor Create(AOwner: TComponent; const ARules: IAtlasWelcomeHeaderRules); reintroduce;
    procedure UpdateContent; override;
    /// <summary>Klick auf einen Knopf wie mit der Maus (auch für Tests).</summary>
    procedure ClickButton(AButton: TAtlasHelpButton);
    /// <summary>Knopf AButton des Bereichs.</summary>
    function Button(AButton: TAtlasHelpButton): TButton;
    /// <summary>„Hilfe und Rückmeldung“ in der Sprache der IDE.</summary>
    class function TitleText: string; static;
    /// <summary>Text des Knopfs AButton.</summary>
    class function ButtonCaption(AButton: TAtlasHelpButton): string; static;
    /// <summary>Quelle der Aktionen.</summary>
    property Source: IAtlasHelpSource read FSource write SetSource;
    /// <summary>Hinweis „Nichts wird automatisch gesendet“.</summary>
    property NoteLabel: TLabel read FNote;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

{ TAtlasWelcomeHelpFrame }

constructor TAtlasWelcomeHelpFrame.Create(AOwner: TComponent; const ARules: IAtlasWelcomeHeaderRules);
var
  mKind: TAtlasHelpButton;
begin
  inherited Create(AOwner);
  FRules := ARules;
  for mKind := Low(TAtlasHelpButton) to High(TAtlasHelpButton) do
  begin
    FButtons[mKind] := TButton.Create(Self);
    FButtons[mKind].Parent := Body;
    FButtons[mKind].Caption := ButtonCaption(mKind);
    FButtons[mKind].Tag := Ord(mKind);
    FButtons[mKind].OnClick := ButtonClick;
  end;
  FNote := TLabel.Create(Self);
  FNote.Parent := Body;
  FNote.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(FNote, clGrayText);
  FNote.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHelpNote);
  Body.OnResize := BodyResize;
  UpdateContent;
end;

procedure TAtlasWelcomeHelpFrame.SetSource(const AValue: IAtlasHelpSource);
begin
  FSource := AValue;
  UpdateContent;
end;

function TAtlasWelcomeHelpFrame.BodyHeight: Integer;
begin
  // Für die aktuelle Breite: Der Frame „Atlas“ setzt erst die Breite, dann die Höhe.
  Arrange;
  Result := Max(FContentHeight, ScaleValue(cMinBodyHeight));
end;

procedure TAtlasWelcomeHelpFrame.UpdateContent;
var
  mKind: TAtlasHelpButton;
  mKeys: Boolean;
  mOldHeight: Integer;
begin
  mOldHeight := FContentHeight;
  mKeys := (FSource <> nil) and FSource.KeysAvailable;
  for mKind := Low(TAtlasHelpButton) to High(TAtlasHelpButton) do
  begin
    FButtons[mKind].Enabled := (FSource <> nil) and FRules.HelpEnabled(mKind, mKeys);
  end;
  Arrange;
  inherited;
  if mOldHeight <> FContentHeight then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasWelcomeHelpFrame.Arrange;
var
  mLeft, mRight, mButtonLeft, mButtonTop, mButtonWidth: Integer;
  mKind: TAtlasHelpButton;
  mMeasure: TBitmap;
begin
  // Ohne Fenster lässt sich kein Text messen; CreateWnd holt UpdateContent nach.
  if FArranging or (FNote = nil) or not HasWindow then
  begin
    Exit;
  end;
  FArranging := True;
  try
    // Breite des Frames statt der Inhaltsfläche: Die richtet sich erst später nach dem Frame aus.
    mLeft := ScaleValue(cIndent);
    mRight := ClientWidth - ScaleValue(cIndent);
    mButtonLeft := mLeft;
    mButtonTop := ScaleValue(cGap) div 2;
    mMeasure := TBitmap.Create;
    try
      mMeasure.Canvas.Font.Assign(Font);
      for mKind := Low(TAtlasHelpButton) to High(TAtlasHelpButton) do
      begin
        mButtonWidth := mMeasure.Canvas.TextWidth(FButtons[mKind].Caption) + 2 * ScaleValue(cButtonPadding);
        if (mButtonLeft > mLeft) and (mButtonLeft + mButtonWidth > mRight) then
        begin
          mButtonLeft := mLeft;
          Inc(mButtonTop, ScaleValue(cButtonHeight) + ScaleValue(cGap) div 2);
        end;
        FButtons[mKind].SetBounds(mButtonLeft, mButtonTop, mButtonWidth, ScaleValue(cButtonHeight));
        Inc(mButtonLeft, mButtonWidth + ScaleValue(cGap) div 2);
      end;
    finally
      mMeasure.Free;
    end;
    FNote.SetBounds(mLeft, mButtonTop + ScaleValue(cButtonHeight) + ScaleValue(cGap) div 2, FNote.Width, FNote.Height);
    FContentHeight := FNote.Top + FNote.Height + ScaleValue(cGap) div 2;
  finally
    FArranging := False;
  end;
end;

procedure TAtlasWelcomeHelpFrame.BodyResize(Sender: TObject);
begin
  Rearrange(Arrange, FContentHeight);
end;

procedure TAtlasWelcomeHelpFrame.ButtonClick(Sender: TObject);
begin
  ClickButton(TAtlasHelpButton((Sender as TButton).Tag));
end;

procedure TAtlasWelcomeHelpFrame.ClickButton(AButton: TAtlasHelpButton);
var
  mSource: IAtlasHelpSource;
begin
  if (FSource = nil) or not FButtons[AButton].Enabled then
  begin
    Exit;
  end;
  mSource := FSource;
  // Nicht im Klick des Knopfs: „Problem melden“ zeigt einen modalen Dialog.
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      case AButton of
        TAtlasHelpButton.Docs:
          mSource.OpenDocs;
        TAtlasHelpButton.Keys:
          mSource.ShowKeys;
        TAtlasHelpButton.Donate:
          mSource.Donate;
      else
        mSource.ReportProblem;
      end;
    end);
end;

function TAtlasWelcomeHelpFrame.Button(AButton: TAtlasHelpButton): TButton;
begin
  Result := FButtons[AButton];
end;

class function TAtlasWelcomeHelpFrame.TitleText: string;
begin
  Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHelpTitle);
end;

class function TAtlasWelcomeHelpFrame.ButtonCaption(AButton: TAtlasHelpButton): string;
begin
  case AButton of
    TAtlasHelpButton.Docs:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHelpDocs);
    TAtlasHelpButton.Keys:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHelpKeys);
    TAtlasHelpButton.Donate:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHelpDonate);
  else
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHelpReport);
  end;
end;

end.
