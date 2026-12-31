/// <summary>Reaktionen unter einem Kommentar im Fenster „Atlas-Issue“ (#2457): ein Schild je Reaktion, zuletzt „＋“ zum
/// Auswählen.</summary>
/// <remarks>
/// Reaktionen unter einem Kommentar (#2457), reine VCL ohne Open Tools API:
///   (👍 3) (👀 1) (+)
/// - Die eigene Reaktion ist hervorgehoben; ein Klick entfernt sie, jeder andere reagiert selbst.
/// - „＋“ öffnet ein Menü mit den Reaktionen des Trackers, eigene haben ein Häkchen.
/// - Die Leiste ändert ihre Schilder nicht selbst: Sie meldet den Wunsch über OnToggle, den neuen Stand bekommt sie
///   mit SetChips.
/// Zeichen, Personen und Gründe liefert der Aufrufer; die Leiste kennt weder Tracker noch Namen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.ReactionBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.ChipBar;

type
  /// <summary>Eine Reaktion, gezeigt oder zur Auswahl.</summary>
  TAtlasIssueReactionChip = record
    /// <summary>Name beim Tracker, z. B. „thumbs-up“; damit meldet OnToggle sie.</summary>
    Name: string;
    /// <summary>Zeichen; ohne eigenes der Name.</summary>
    Symbol: string;
    /// <summary>Personen als Tooltip; '' = unbekannt. Zählt nicht in der Auswahl.</summary>
    Hint: string;
    /// <summary>Zahl der Personen; zählt nicht in der Auswahl.</summary>
    Count: Integer;
    /// <summary>Der angemeldete Benutzer ist dabei; zählt nicht in der Auswahl.</summary>
    Own: Boolean;
  end;

  /// <summary>Schild, dem die Tasten gelten; auch in einer neuen Leiste wiederzufinden.</summary>
  TAtlasIssueReactionMark = record
    /// <summary>Stelle des Schilds; -1 ohne.</summary>
    Index: Integer;
    /// <summary>Name der Reaktion; '' bei „＋“ und ohne Schild.</summary>
    Name: string;
    /// <summary>Es ist „＋“.</summary>
    OnPlus: Boolean;
  end;

  /// <summary>Reaktionen eines Kommentars.</summary>
  TAtlasIssueReactionBar = class(TAtlasIssueChipBar)
  private
    /// <summary>Gezeigte Reaktionen.</summary>
    FReactions: TArray<TAtlasIssueReactionChip>;
    /// <summary>Reaktionen in der Auswahl „＋“.</summary>
    FChoice: TArray<TAtlasIssueReactionChip>;
    /// <summary>Warum man nicht reagieren kann; '' = man kann.</summary>
    FLock: string;
    /// <summary>Menü zu „＋“; entsteht beim ersten Öffnen.</summary>
    FMenu: TPopupMenu;
    /// <summary>Empfänger der Wünsche.</summary>
    FOnToggle: TProc<string, Boolean>;
    /// <summary>„＋“ steht hinter den Reaktionen.</summary>
    function HasPlus: Boolean;
    /// <summary>Stelle der gezeigten Reaktion AName (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Tooltip AHint, gesperrt mit dem Grund dahinter.</summary>
    function LockedHint(const AHint: string): string;
    /// <summary>Wunsch zu AName melden: entfernen, wenn es die eigene ist, sonst setzen.</summary>
    procedure Toggle(const AName: string);
    /// <summary>Eintrag des Menüs gewählt.</summary>
    procedure MenuClick(Sender: TObject);
  protected
    /// <inheritdoc/>
    procedure ChipClick(AIndex: Integer); override;
    /// <summary>Gefülltes Menü an der Stelle APoint des Bildschirms aufklappen.</summary>
    procedure ShowMenu(const APoint: TPoint); virtual;
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Reaktionen AChips auf der Fläche AColors.Surface zeigen; die Tasten gelten weiter derselben Reaktion
    /// bzw. „＋“.</summary>
    procedure SetChips(const AChips: TArray<TAtlasIssueReactionChip>; const AColors: TAtlasColors);
    /// <summary>Auswahl AChoice für „＋“ setzen; leer = ohne „＋“. ALock: warum man nicht reagieren kann; dann ruhen
    /// alle Klicks, „＋“ fehlt, und der Grund steht im Tooltip hinter den Personen. '' = man kann.</summary>
    procedure SetChoice(const AChoice: TArray<TAtlasIssueReactionChip>; const ALock: string);
    /// <summary>Schild, dem die Tasten gelten.</summary>
    function Mark: TAtlasIssueReactionMark;
    /// <summary>Tasten dem Schild AMark geben: derselben Reaktion bzw. „＋“, ohne sie dem an derselben Stelle.
    /// </summary>
    procedure Select(const AMark: TAtlasIssueReactionMark);
    /// <summary>Menü mit der Auswahl füllen, ohne es zu zeigen.</summary>
    procedure PrepareMenu;
    /// <summary>Menü zu „＋“; nil vor PrepareMenu.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Reaktion (Name) angeklickt oder gewählt: True = setzen, False = entfernen.</summary>
    property OnToggle: TProc<string, Boolean> read FOnToggle write FOnToggle;
  end;

implementation

uses
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Tracker.Issues.Hosting.ChipLook,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Text des letzten Schilds.</summary>
  cPlus = '+';
  /// <summary>Trennt im Menü Zeichen und Name.</summary>
  cMenuGap = '  ';

{ TAtlasIssueReactionBar }

constructor TAtlasIssueReactionBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Pill := True;
end;

function TAtlasIssueReactionBar.HasPlus: Boolean;
begin
  Result := (FLock = '') and (Length(FChoice) > 0);
end;

function TAtlasIssueReactionBar.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FReactions) do
  begin
    if SameText(FReactions[mIndex].Name, AName) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

function TAtlasIssueReactionBar.LockedHint(const AHint: string): string;
begin
  Result := AHint;
  if (AHint <> '') and (FLock <> '') then
  begin
    Result := Result + #13#10;
  end;
  Result := Result + FLock;
end;

function TAtlasIssueReactionBar.Mark: TAtlasIssueReactionMark;
begin
  Result.Index := Current;
  Result.OnPlus := Result.Index > High(FReactions);
  Result.Name := '';
  if (Result.Index >= 0) and not Result.OnPlus then
  begin
    Result.Name := FReactions[Result.Index].Name;
  end;
end;

procedure TAtlasIssueReactionBar.Select(const AMark: TAtlasIssueReactionMark);
begin
  if AMark.OnPlus then
  begin
    Current := High(Chips);
  end
  else if IndexOf(AMark.Name) >= 0 then
  begin
    Current := IndexOf(AMark.Name);
  end
  else
  begin
    Current := AMark.Index;
  end;
end;

procedure TAtlasIssueReactionBar.SetChips(const AChips: TArray<TAtlasIssueReactionChip>; const AColors: TAtlasColors);
var
  mChips: TArray<TAtlasIssueChip>;
  mIndex: Integer;
  mMark: TAtlasIssueReactionMark;
begin
  // Neue Reaktionen verschieben die Schilder: die der Tasten am Namen wiederfinden.
  mMark := Mark;
  FReactions := AChips;
  mChips := nil;
  SetLength(mChips, Length(FReactions) + Ord(HasPlus));
  for mIndex := 0 to High(FReactions) do
  begin
    mChips[mIndex].Text := FReactions[mIndex].Symbol + ' ' + IntToStr(FReactions[mIndex].Count);
    mChips[mIndex].Hint := LockedHint(FReactions[mIndex].Hint);
    mChips[mIndex].Active := FReactions[mIndex].Own;
    mChips[mIndex].Clickable := FLock = '';
  end;
  if HasPlus then
  begin
    mIndex := High(mChips);
    mChips[mIndex].Text := cPlus;
    mChips[mIndex].Hint := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.AddHint);
    mChips[mIndex].Active := False;
    mChips[mIndex].Clickable := True;
  end;
  ShowChips(mChips, AColors);
  Select(mMark);
end;

procedure TAtlasIssueReactionBar.SetChoice(const AChoice: TArray<TAtlasIssueReactionChip>; const ALock: string);
begin
  FChoice := AChoice;
  FLock := ALock;
  SetChips(FReactions, Colors);
end;

procedure TAtlasIssueReactionBar.Toggle(const AName: string);
var
  mToggle: TProc<string, Boolean>;
  mName: string;
  mIndex: Integer;
begin
  // Eigene Variablen: Der Empfänger darf Schilder und OnToggle dabei ersetzen.
  mToggle := FOnToggle;
  mName := AName;
  mIndex := IndexOf(mName);
  if Assigned(mToggle) then
  begin
    mToggle(mName, (mIndex < 0) or not FReactions[mIndex].Own);
  end;
end;

procedure TAtlasIssueReactionBar.ChipClick(AIndex: Integer);
begin
  if AIndex <= High(FReactions) then
  begin
    Toggle(FReactions[AIndex].Name);
  end
  else
  begin
    PrepareMenu;
    ShowMenu(ClientToScreen(TPoint.Create(Rects[AIndex].Left, Rects[AIndex].Bottom)));
  end;
end;

procedure TAtlasIssueReactionBar.PrepareMenu;
var
  mIndex, mShown: Integer;
  mCaption: string;
begin
  if FMenu = nil then
  begin
    FMenu := TPopupMenu.Create(Self);
  end;
  FMenu.Items.Clear;
  for mIndex := 0 to High(FChoice) do
  begin
    mCaption := FChoice[mIndex].Name;
    if FChoice[mIndex].Symbol <> mCaption then
    begin
      mCaption := FChoice[mIndex].Symbol + cMenuGap + mCaption;
    end;
    mShown := IndexOf(FChoice[mIndex].Name);
    TAtlasMenus.Add(FMenu, mCaption.Replace('&', '&&'), mIndex, MenuClick).Checked := (mShown >= 0) and
      FReactions[mShown].Own;
  end;
end;

procedure TAtlasIssueReactionBar.MenuClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TMenuItem).Tag;
  // Die Auswahl kann ersetzt worden sein, während das Menü offen war.
  if mIndex <= High(FChoice) then
  begin
    Toggle(FChoice[mIndex].Name);
  end;
end;

procedure TAtlasIssueReactionBar.ShowMenu(const APoint: TPoint);
begin
  FMenu.Popup(APoint.X, APoint.Y);
end;

end.
