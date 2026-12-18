/// <summary>Menü der Regex-Bausteine an der Suchleiste.</summary>
/// <remarks>
/// Menü der Regex-Bausteine (#2293) am Schalter „.*“ bzw. am Ersetzen-Feld der Suchleiste, reine VCL: Gruppen
/// Allgemein, Delphi und Eigene (search.regexSnippets) bzw. die Ersatz-Bausteine; je Eintrag Name und Ausdruck, im
/// Hinweis Ausdruck und Beispiel. Ein Klick fügt den Baustein an der Markierung des Felds ein (IAtlasRegexSnippets)
/// und meldet das über OnInserted; die Leiste schaltet dann Regex an. Im Modus „Bezeichner“ sind Bausteine für
/// Kommentare und Strings ausgegraut. Ungültige eigene Bausteine erscheinen nicht; ihre Namen liefert Errors.</remarks>
unit Atlas.IDE.Search.Find.Hosting.SnippetMenu;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Baustein eingefügt: Feld, in das er kam.</summary>
  TAtlasSnippetInserted = reference to procedure(ABox: TComboBox);

  TAtlasSearchSnippetMenu = class(TComponent)
  private
    FMenu: TPopupMenu;
    FBox: TComboBox;
    FSnippets: TArray<TAtlasRegexSnippet>;
    FOnInserted: TAtlasSnippetInserted;
    /// <summary>Fügt die Überschrift der Gruppe AGroup an, mit Trennstrich nach vorigen Einträgen.</summary>
    procedure AddHeading(AGroup: TAtlasRegexSnippetGroup);
    /// <summary>Fügt den Baustein AIndex an; im Modus Bezeichner sind Bausteine für Kommentare und Strings
    /// grau.</summary>
    procedure AddSnippet(AIndex: Integer; AIdentifier: Boolean);
    /// <summary>Klick auf einen Baustein: fügt ihn ein.</summary>
    procedure ItemClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Menü für ABox füllen: Ersatz-Bausteine (AReplace) oder Such-Bausteine samt eigenen aus AOwnJson;
    /// AIdentifier graut Bausteine für Kommentare und Strings aus. Liefert die Namen ungültiger eigener Bausteine.
    /// </summary>
    function Fill(ABox: TComboBox; AReplace: Boolean; const AOwnJson: string; AIdentifier: Boolean): string;
    /// <summary>Menü an APoint (Bildschirm) zeigen.</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Baustein AIndex (Reihenfolge von Fill) einfügen, wie ein Klick.</summary>
    procedure Choose(AIndex: Integer);
    /// <summary>Name eines Bausteins im Menü (eingebaute in der Sprache von Base).</summary>
    class function Caption(const ASnippet: TAtlasRegexSnippet): string; static;
    /// <summary>Das Kontextmenü.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Bausteine im Menü.</summary>
    property Snippets: TArray<TAtlasRegexSnippet> read FSnippets;
    /// <summary>Wird ausgelöst, nachdem ein Baustein eingefügt wurde.</summary>
    property OnInserted: TAtlasSnippetInserted read FOnInserted write FOnInserted;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.Services;

const
  cNames: array[TAtlasRegexSnippetId] of TAtlasFindTextId = (TAtlasFindTextId.SnippetOwn,
    TAtlasFindTextId.SnippetWordBoundary, TAtlasFindTextId.SnippetAnyLazy, TAtlasFindTextId.SnippetGroup,
    TAtlasFindTextId.SnippetLineStart, TAtlasFindTextId.SnippetLineEnd, TAtlasFindTextId.SnippetDigits,
    TAtlasFindTextId.SnippetStringLiteral, TAtlasFindTextId.SnippetIdentifier, TAtlasFindTextId.SnippetTypeCast,
    TAtlasFindTextId.SnippetDirective, TAtlasFindTextId.SnippetMethodHead, TAtlasFindTextId.SnippetHexNumber,
    TAtlasFindTextId.SnippetLineComment, TAtlasFindTextId.SnippetBraceComment, TAtlasFindTextId.SnippetParenComment,
    TAtlasFindTextId.SnippetReplaceWhole, TAtlasFindTextId.SnippetReplaceGroup, TAtlasFindTextId.SnippetReplaceNamed,
    TAtlasFindTextId.SnippetReplaceDollar);
  cGroups: array[TAtlasRegexSnippetGroup] of TAtlasFindTextId = (TAtlasFindTextId.SnippetGeneral,
    TAtlasFindTextId.SnippetDelphi, TAtlasFindTextId.SnippetOwn, TAtlasFindTextId.SnippetReplace);

{ TAtlasSearchSnippetMenu }

constructor TAtlasSearchSnippetMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMenu := TPopupMenu.Create(Self);
  FMenu.AutoHotkeys := maManual;
end;

class function TAtlasSearchSnippetMenu.Caption(const ASnippet: TAtlasRegexSnippet): string;
begin
  if ASnippet.Id = TAtlasRegexSnippetId.Own then
  begin
    Result := ASnippet.Name;
  end
  else
  begin
    Result := TAtlasFindStrings.Text(cNames[ASnippet.Id]);
  end;
end;

procedure TAtlasSearchSnippetMenu.AddHeading(AGroup: TAtlasRegexSnippetGroup);
var
  mItem: TMenuItem;
begin
  if FMenu.Items.Count > 0 then
  begin
    FMenu.Items.Add(NewLine);
  end;
  mItem := TMenuItem.Create(FMenu);
  mItem.Caption := TAtlasFindStrings.Text(cGroups[AGroup]);
  mItem.Enabled := False;
  FMenu.Items.Add(mItem);
end;

procedure TAtlasSearchSnippetMenu.AddSnippet(AIndex: Integer; AIdentifier: Boolean);
var
  mItem: TMenuItem;
  mSnippet: TAtlasRegexSnippet;
begin
  mSnippet := FSnippets[AIndex];
  mItem := TMenuItem.Create(FMenu);
  // Name links, Ausdruck rechts (Tab); & im Ausdruck nicht als Zugriffstaste.
  mItem.Caption := Caption(mSnippet).Replace('&', '&&') + #9 + mSnippet.Pattern.Replace('&', '&&');
  mItem.Hint := mSnippet.Pattern;
  if mSnippet.Example <> '' then
  begin
    mItem.Hint := mItem.Hint + ' · ' + TAtlasFindStrings.Fmt(TAtlasFindTextId.SnippetExample, [mSnippet.Example]);
  end;
  mItem.Enabled := not (AIdentifier and mSnippet.NeedsComments);
  if not mItem.Enabled then
  begin
    mItem.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SnippetIdentifierOff);
  end;
  mItem.Tag := AIndex;
  mItem.OnClick := ItemClick;
  FMenu.Items.Add(mItem);
end;

function TAtlasSearchSnippetMenu.Fill(ABox: TComboBox; AReplace: Boolean; const AOwnJson: string;
  AIdentifier: Boolean): string;
var
  mErrors: TArray<TAtlasRegexSnippetError>;
  mError: TAtlasRegexSnippetError;
  mIndex: Integer;
  mGroup: TAtlasRegexSnippetGroup;
  mFirst: Boolean;
begin
  Result := '';
  FBox := ABox;
  FMenu.Items.Clear;
  FSnippets := nil;
  if FindSnippets = nil then
  begin
    Exit;
  end;
  if AReplace then
  begin
    FSnippets := FindSnippets.Replace;
  end
  else
  begin
    FSnippets := FindSnippets.Search + FindSnippets.Own(AOwnJson, mErrors);
    for mError in mErrors do
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + mError.Name;
    end;
  end;
  mFirst := True;
  mGroup := TAtlasRegexSnippetGroup.General;
  for mIndex := 0 to High(FSnippets) do
  begin
    if mFirst or (FSnippets[mIndex].Group <> mGroup) then
    begin
      mGroup := FSnippets[mIndex].Group;
      AddHeading(mGroup);
      mFirst := False;
    end;
    AddSnippet(mIndex, AIdentifier);
  end;
end;

procedure TAtlasSearchSnippetMenu.Popup(const APoint: TPoint);
begin
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasSearchSnippetMenu.Choose(AIndex: Integer);
var
  mInsert: TAtlasRegexSnippetInsert;
begin
  if (FBox = nil) or (AIndex < 0) or (AIndex > High(FSnippets)) or (FindSnippets = nil) then
  begin
    Exit;
  end;
  mInsert := FindSnippets.Insert(FBox.Text, FBox.SelStart, FBox.SelLength, FSnippets[AIndex]);
  FBox.Text := mInsert.Text;
  FBox.SelStart := mInsert.Caret;
  FBox.SelLength := 0;
  if Assigned(FOnInserted) then
  begin
    FOnInserted(FBox);
  end;
end;

procedure TAtlasSearchSnippetMenu.ItemClick(Sender: TObject);
begin
  if Sender is TMenuItem then
  begin
    Choose(TMenuItem(Sender).Tag);
  end;
end;

end.
