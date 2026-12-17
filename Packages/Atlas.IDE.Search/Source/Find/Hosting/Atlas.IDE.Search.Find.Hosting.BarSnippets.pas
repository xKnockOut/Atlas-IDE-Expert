/// <summary>Regex-Bausteine an der Suchleiste: Menü öffnen, einfügen, ungültige Bausteine melden.</summary>
/// <remarks>
/// Regex-Bausteine (#2293) an der Suchleiste, reine VCL: verbindet das Menü (TAtlasSearchSnippetMenu) mit den Feldern
/// der Leiste. Öffnet es über die Pfeile am Schalter „.*“ und am Ersetzen-Feld, Rechtsklick und Alt+↓ auf „.*“;
/// meldet ungültige eigene Bausteine in der Hinweiszeile; nach dem Einfügen Regex an, Suche bzw. Vorschau neu und
/// die Schreibmarke hinter den Baustein. Gehört der Leiste (Owner); Find liefert es zu ihr.</remarks>
unit Atlas.IDE.Search.Find.Hosting.BarSnippets;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Search.Find.Hosting.BarFields,
  Atlas.IDE.Search.Find.Hosting.SnippetMenu;

type
  TAtlasSearchBarSnippets = class(TComponent)
  private
    FMenu: TAtlasSearchSnippetMenu;
    FFields: TAtlasSearchBarFields;
    FNotice: TProc<string>;
    /// <summary>Tastendruck auf „.*“, wie ihn die Leiste vorher behandelte.</summary>
    FRegexKeyDown: TKeyEvent;
    /// <summary>Pfeil am Schalter „.*“ oder am Ersetzen-Feld: öffnet das Menü für das jeweilige Feld.</summary>
    procedure MenuButtonClick(Sender: TObject);
    /// <summary>Rechtsklick auf „.*“: öffnet das Menü, wenn Regex erlaubt ist.</summary>
    procedure RegexContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    /// <summary>Alt+↓ auf „.*“ öffnet das Menü; andere Tasten gehen an den bisherigen Handler.</summary>
    procedure RegexKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Baustein eingefügt: Regex an, Suche bzw. Vorschau neu, Fokus ins Feld.</summary>
    procedure Inserted(ABox: TComboBox);
  public
    /// <summary>An die Felder der Leiste AOwner hängen (nach deren Aufbau); ANotice zeigt eine Meldung in der
    /// Hinweiszeile.</summary>
    constructor Create(AOwner: TComponent; AFields: TAtlasSearchBarFields; const ANotice: TProc<string>);
      reintroduce;
    /// <summary>Menü für das Such- bzw. Ersetzen-Feld füllen, ohne es zu zeigen; meldet ungültige eigene
    /// Bausteine in der Hinweiszeile.</summary>
    procedure Fill(AReplace: Boolean);
    /// <summary>Menü unter dem Pfeil am Schalter „.*“ bzw. am Ersetzen-Feld zeigen.</summary>
    procedure Show(AReplace: Boolean);
    /// <summary>Bausteine der Leiste AOwner; nil, wenn sie keine hat.</summary>
    class function Find(AOwner: TComponent): TAtlasSearchBarSnippets; static;
    /// <summary>Menü der Regex-Bausteine.</summary>
    property Menu: TAtlasSearchSnippetMenu read FMenu;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Vcl.Controls.ToggleButton,
  Atlas.IDE.Search.Find.Hosting.Texts;

{ TAtlasSearchBarSnippets }

constructor TAtlasSearchBarSnippets.Create(AOwner: TComponent; AFields: TAtlasSearchBarFields;
  const ANotice: TProc<string>);
begin
  inherited Create(AOwner);
  FFields := AFields;
  FNotice := ANotice;
  FMenu := TAtlasSearchSnippetMenu.Create(Self);
  FMenu.OnInserted := Inserted;
  FFields.Parts.RegexMenuButton.OnClick := MenuButtonClick;
  FFields.Parts.ReplaceMenuButton.OnClick := MenuButtonClick;
  // Rechtsklick und Alt+↓ auf „.*“ öffnen die Bausteine; andere Tasten wie bisher.
  FFields.Parts.RegexBox.OnContextPopup := RegexContextPopup;
  FRegexKeyDown := FFields.Parts.RegexBox.OnKeyDown;
  FFields.Parts.RegexBox.OnKeyDown := RegexKeyDown;
end;

class function TAtlasSearchBarSnippets.Find(AOwner: TComponent): TAtlasSearchBarSnippets;
var
  mIndex: Integer;
begin
  Result := nil;
  if AOwner = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AOwner.ComponentCount - 1 do
  begin
    if AOwner.Components[mIndex] is TAtlasSearchBarSnippets then
    begin
      Result := TAtlasSearchBarSnippets(AOwner.Components[mIndex]);
      Exit;
    end;
  end;
end;

procedure TAtlasSearchBarSnippets.MenuButtonClick(Sender: TObject);
begin
  Show(Sender = FFields.Parts.ReplaceMenuButton);
end;

procedure TAtlasSearchBarSnippets.RegexContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  if FFields.Features.Regex then
  begin
    Handled := True;
    Show(False);
  end;
end;

procedure TAtlasSearchBarSnippets.RegexKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DOWN) and (ssAlt in Shift) and FFields.Features.Regex then
  begin
    Key := 0;
    Show(False);
  end
  else if Assigned(FRegexKeyDown) then
  begin
    FRegexKeyDown(Sender, Key, Shift);
  end;
end;

procedure TAtlasSearchBarSnippets.Fill(AReplace: Boolean);
var
  mBox: TComboBox;
  mInvalid: string;
begin
  mBox := FFields.Parts.TextEdit;
  if AReplace then
  begin
    mBox := FFields.Parts.ReplaceEdit;
  end;
  // Im Modus „Bezeichner“ fallen Kommentare und Strings heraus, auch mit Regex.
  mInvalid := FMenu.Fill(mBox, AReplace, FFields.Features.RegexSnippets, FFields.Parts.IdentifierBox.Checked);
  // Ungültige eigene Bausteine nicht still weglassen, sondern nennen.
  if (mInvalid <> '') and Assigned(FNotice) then
  begin
    FNotice(TAtlasFindStrings.Fmt(TAtlasFindTextId.SnippetInvalid, [mInvalid]));
  end;
end;

procedure TAtlasSearchBarSnippets.Show(AReplace: Boolean);
var
  mAnchor: TControl;
begin
  Fill(AReplace);
  mAnchor := FFields.Parts.RegexMenuButton;
  if AReplace then
  begin
    mAnchor := FFields.Parts.ReplaceMenuButton;
  end;
  if mAnchor.Parent <> nil then
  begin
    FMenu.Popup(mAnchor.ClientToScreen(Point(0, mAnchor.Height)));
  end;
end;

procedure TAtlasSearchBarSnippets.Inserted(ABox: TComboBox);
var
  mCaret: Integer;
  mRegex: TAtlasToggleButton;
begin
  mCaret := ABox.SelStart;
  mRegex := FFields.Parts.RegexBox;
  if ABox = FFields.Parts.ReplaceEdit then
  begin
    // Ersatz-Bausteine gelten nur mit Regex.
    if not mRegex.Checked then
    begin
      mRegex.Checked := True;
    end;
    FFields.ReplaceChanged(ABox);
  end
  else if not mRegex.Checked then
  begin
    // Klick setzt den Haken und meldet die geänderte Suche (OnClick).
    mRegex.Checked := True;
  end
  else
  begin
    FFields.Changed(ABox);
  end;
  if ABox.CanFocus and ABox.Showing then
  begin
    // Der Fokus markiert den ganzen Text: Schreibmarke danach wieder hinter den Baustein.
    ABox.SetFocus;
    ABox.SelStart := mCaret;
    ABox.SelLength := 0;
  end;
end;

end.
