/// <summary>Tests der Reaktionen unter einem Kommentar (#2457): Schilder, Klick, Sperre und Auswahl. Umbruch, Maus und
/// Tasten prüft Atlas.IDE.Tracker.Issues.Hosting.ChipBar.Tests.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.ReactionBar.Tests;

interface

uses
  System.Types,
  System.SysUtils,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.ReactionBar;

type
  /// <summary>Leiste, die ihr Menü nicht aufklappt, sondern sich die Stelle merkt.</summary>
  TAtlasQuietReactionBar = class(TAtlasIssueReactionBar)
  private
    /// <summary>Stelle des letzten Menüs auf dem Bildschirm.</summary>
    FPopupPoint: TPoint;
    /// <summary>So oft wurde das Menü verlangt.</summary>
    FPopups: Integer;
  protected
    /// <inheritdoc/>
    procedure ShowMenu(const APoint: TPoint); override;
  end;

  /// <summary>Tests von TAtlasIssueReactionBar auf einem Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueReactionBarTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Fenster, auf dem die Leiste liegt.</summary>
    FHost: TForm;
    /// <summary>Die Leiste; gehört FHost.</summary>
    FBar: TAtlasQuietReactionBar;
    /// <summary>Gemeldete Wünsche, z. B. „+eyes -rocket“.</summary>
    FLog: string;
    /// <summary>Zwei Reaktionen zeigen: „thumbs-up“ von anderen, „eyes“ auch eigene.</summary>
    procedure ShowSample;
    /// <summary>Auswahl „thumbs-up“, „eyes“ und „party“ (ohne Zeichen) setzen, gesperrt mit ALock.</summary>
    procedure ShowChoice(const ALock: string);
    /// <summary>Texte der Schilder, durch „|“ getrennt.</summary>
    function Texts: string;
    /// <summary>Gemeldete Wünsche, danach leer.</summary>
    function Taken: string;
  public
    /// <summary>Leiste auf einem Fenster, die Wünsche aufschreibt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Fenster frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zeichen und Zahl, eigene hervorgehoben, Personen im Tooltip.</summary>
    [Test]
    procedure ShowsSymbolAndCount;
    /// <summary>Klick setzt eine fremde Reaktion auch als eigene und entfernt eine eigene.</summary>
    [Test]
    procedure ClickToggles;
    /// <summary>„＋“ steht zuletzt und nur, wenn es etwas zu wählen gibt und nichts gesperrt ist.</summary>
    [Test]
    procedure PlusOnlyWithChoice;
    /// <summary>Gesperrt: kein Klick, kein Tab; der Tooltip nennt die Personen und den Grund.</summary>
    [Test]
    procedure LockedBarRests;
    /// <summary>„＋“ öffnet das Menü unter sich.</summary>
    [Test]
    procedure PlusOpensMenuBelow;
    /// <summary>Menü mit Zeichen und Name; eigene mit Häkchen. Ohne Zeichen steht der Name nur einmal da.</summary>
    [Test]
    procedure MenuListsChoice;
    /// <summary>Eintrag setzt die Reaktion, ein Häkchen entfernt sie; es gilt der Stand beim Klick.</summary>
    [Test]
    procedure MenuToggles;
    /// <summary>Kommen Reaktionen dazu oder fallen weg, gelten die Tasten weiter derselben.</summary>
    [Test]
    procedure KeysStayOnTheirReaction;
    /// <summary>Der neue Stand darf schon während des Klicks kommen.</summary>
    [Test]
    procedure ClickMayReplaceChips;
    /// <summary>Ohne Reaktionen und ohne Auswahl ist nichts zu sehen und nichts anzuklicken.</summary>
    [Test]
    procedure EmptyBar;
    /// <summary>Tooltip an „＋“ auf Englisch.</summary>
    [Test]
    procedure EnglishText;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.ChipBar.Tests;

const
  /// <summary>Daumen hoch und Augen.</summary>
  cThumb = #$D83D#$DC4D;
  cEyes = #$D83D#$DC40;
  cWidth = 2000;

/// <summary>Reaktion mit Name, Zeichen, Tooltip und Zahl.</summary>
function Chip(const AName, ASymbol, AHint: string; ACount: Integer; AOwn: Boolean): TAtlasIssueReactionChip;
begin
  Result := Default(TAtlasIssueReactionChip);
  Result.Name := AName;
  Result.Symbol := ASymbol;
  Result.Hint := AHint;
  Result.Count := ACount;
  Result.Own := AOwn;
end;

{ TAtlasQuietReactionBar }

procedure TAtlasQuietReactionBar.ShowMenu(const APoint: TPoint);
begin
  FPopupPoint := APoint;
  Inc(FPopups);
end;

{ TAtlasIssueReactionBarTests }

procedure TAtlasIssueReactionBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := '';
  FHost := TForm.CreateNew(nil);
  FBar := TAtlasQuietReactionBar.Create(FHost);
  FBar.Width := cWidth;
  FBar.Parent := FHost;
  FBar.HandleNeeded;
  FBar.OnToggle :=
    procedure(AName: string; AOn: Boolean)
    begin
      if AOn then
      begin
        FLog := Trim(FLog + ' +' + AName);
      end
      else
      begin
        FLog := Trim(FLog + ' -' + AName);
      end;
    end;
end;

procedure TAtlasIssueReactionBarTests.TearDown;
begin
  FreeAndNil(FHost);
  FBar := nil;
  FLog := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueReactionBarTests.ShowSample;
begin
  FBar.SetChips(TArray<TAtlasIssueReactionChip>.Create(Chip('thumbs-up', cThumb, 'Anna, Ben und 1 weitere', 3, False),
    Chip('eyes', cEyes, 'Carl', 1, True)), TAtlasColors.Light);
end;

procedure TAtlasIssueReactionBarTests.ShowChoice(const ALock: string);
begin
  FBar.SetChoice(TArray<TAtlasIssueReactionChip>.Create(Chip('thumbs-up', cThumb, '', 0, False),
    Chip('eyes', cEyes, '', 0, False), Chip('party', 'party', '', 0, False)), ALock);
end;

function TAtlasIssueReactionBarTests.Texts: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(FBar.Chips) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + '|';
    end;
    Result := Result + FBar.Chips[mIndex].Text;
  end;
end;

function TAtlasIssueReactionBarTests.Taken: string;
begin
  Result := FLog;
  FLog := '';
end;

procedure TAtlasIssueReactionBarTests.ShowsSymbolAndCount;
begin
  ShowSample;
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1', Texts);
  Assert.AreEqual('Anna, Ben und 1 weitere', FBar.Chips[0].Hint);
  Assert.IsFalse(FBar.Chips[0].Active);
  Assert.IsTrue(FBar.Chips[1].Active, 'eigene hervorgehoben');
  Assert.IsTrue(FBar.TabStop);
end;

procedure TAtlasIssueReactionBarTests.ClickToggles;
begin
  ShowSample;
  TAtlasChipBarUser.Click(FBar, 0);
  TAtlasChipBarUser.Click(FBar, 1);
  Assert.AreEqual('+thumbs-up -eyes', Taken);
  FBar.OnToggle := nil;
  TAtlasChipBarUser.Click(FBar, 0);
  Assert.AreEqual('', Taken, 'ohne Empfänger geschieht nichts');
end;

procedure TAtlasIssueReactionBarTests.PlusOnlyWithChoice;
begin
  ShowChoice('');
  Assert.AreEqual('+', Texts, 'noch keine Reaktion');
  ShowSample;
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1|+', Texts);
  Assert.AreEqual('Reaktion hinzufügen', FBar.Chips[2].Hint);
  Assert.IsFalse(FBar.Chips[2].Active);
  ShowChoice('Kein Token');
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1', Texts, 'gesperrt');
  FBar.SetChoice(nil, '');
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1', Texts, 'nichts zu wählen');
end;

procedure TAtlasIssueReactionBarTests.LockedBarRests;
begin
  FBar.SetChips(TArray<TAtlasIssueReactionChip>.Create(Chip('eyes', cEyes, 'Carl', 1, True),
    Chip('rocket', 'R', '', 2, False)), TAtlasColors.Light);
  ShowChoice('Kein Token');
  Assert.AreEqual('Carl'#13#10'Kein Token', FBar.Chips[0].Hint);
  Assert.AreEqual('Kein Token', FBar.Chips[1].Hint, 'Personen unbekannt');
  Assert.IsTrue(FBar.Chips[0].Active, 'eigene bleibt erkennbar');
  Assert.IsFalse(FBar.TabStop);
  TAtlasChipBarUser.Click(FBar, 0);
  Assert.IsFalse(TAtlasChipBarUser.Press(FBar, VK_RETURN));
  Assert.AreEqual('', Taken);
  ShowChoice('');
  Assert.AreEqual('Carl', FBar.Chips[0].Hint, 'wieder frei');
  TAtlasChipBarUser.Click(FBar, 0);
  Assert.AreEqual('-eyes', Taken);
end;

procedure TAtlasIssueReactionBarTests.PlusOpensMenuBelow;
var
  mPoint: TPoint;
begin
  ShowSample;
  ShowChoice('');
  TAtlasChipBarUser.Click(FBar, 2);
  Assert.AreEqual(1, FBar.FPopups);
  mPoint := FBar.ClientToScreen(TPoint.Create(FBar.Rects[2].Left, FBar.Rects[2].Bottom));
  Assert.AreEqual(mPoint.X, FBar.FPopupPoint.X);
  Assert.AreEqual(mPoint.Y, FBar.FPopupPoint.Y);
  Assert.AreEqual(3, Integer(FBar.Menu.Items.Count));
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual(2, FBar.FPopups, 'auch mit Enter');
  Assert.AreEqual(3, Integer(FBar.Menu.Items.Count), 'jedes Mal neu gefüllt');
  Assert.AreEqual('', Taken);
end;

procedure TAtlasIssueReactionBarTests.MenuListsChoice;
begin
  ShowSample;
  ShowChoice('');
  FBar.PrepareMenu;
  Assert.AreEqual(cThumb + '  thumbs-up', FBar.Menu.Items[0].Caption);
  Assert.AreEqual(cEyes + '  eyes', FBar.Menu.Items[1].Caption);
  Assert.AreEqual('party', FBar.Menu.Items[2].Caption);
  Assert.IsFalse(FBar.Menu.Items[0].Checked, 'nur von anderen');
  Assert.IsTrue(FBar.Menu.Items[1].Checked, 'eigene');
end;

procedure TAtlasIssueReactionBarTests.MenuToggles;
begin
  ShowSample;
  ShowChoice('');
  FBar.PrepareMenu;
  FBar.Menu.Items[0].Click;
  FBar.Menu.Items[1].Click;
  FBar.Menu.Items[2].Click;
  Assert.AreEqual('+thumbs-up -eyes +party', Taken);
  FBar.SetChips(nil, TAtlasColors.Light);
  FBar.Menu.Items[1].Click;
  Assert.AreEqual('+eyes', Taken, 'inzwischen im Browser entfernt');
end;

procedure TAtlasIssueReactionBarTests.KeysStayOnTheirReaction;
begin
  ShowSample;
  ShowChoice('');
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  FBar.SetChips(TArray<TAtlasIssueReactionChip>.Create(Chip('rocket', 'R', '', 1, False),
    Chip('thumbs-up', cThumb, '', 1, False), Chip('eyes', cEyes, '', 1, True)), TAtlasColors.Light);
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual('-eyes', Taken, 'dieselbe Reaktion');
  FBar.SetChips(TArray<TAtlasIssueReactionChip>.Create(Chip('rocket', 'R', '', 1, False)), TAtlasColors.Light);
  TAtlasChipBarUser.Press(FBar, VK_LEFT);
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual('+rocket', Taken, 'weggefallen: „＋“ rückt nach');
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  ShowSample;
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual(1, FBar.FPopups, '„＋“ bleibt „＋“');
end;

procedure TAtlasIssueReactionBarTests.ClickMayReplaceChips;
begin
  ShowSample;
  FBar.OnToggle :=
    procedure(AName: string; AOn: Boolean)
    begin
      FBar.SetChips(nil, TAtlasColors.Light);
      FBar.OnToggle := nil;
      FLog := AName;
    end;
  TAtlasChipBarUser.Click(FBar, 1);
  Assert.AreEqual('eyes', Taken);
  Assert.AreEqual('', Texts);
end;

procedure TAtlasIssueReactionBarTests.EmptyBar;
var
  mHeight: Integer;
begin
  mHeight := FBar.Height;
  ShowSample;
  Assert.IsTrue(FBar.Height > mHeight);
  FBar.SetChips(nil, TAtlasColors.Light);
  Assert.AreEqual(mHeight, FBar.Height);
  Assert.IsFalse(FBar.TabStop);
end;

procedure TAtlasIssueReactionBarTests.EnglishText;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  ShowChoice('');
  Assert.AreEqual('Add reaction', FBar.Chips[0].Hint);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueReactionBarTests);

end.
