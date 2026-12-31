/// <summary>Nachricht im Fenster „Atlas-Commits aufteilen“ (#2589): Text je Zeile, Umbenennen, Tippen.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.MessageEdit.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.MessageEdit;

type
  /// <summary>TAtlasCommitSplitMessageEdit mit einem Textfeld in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitMessageEditTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FCaption: TLabel;
    FMemo: TMemo;
    FEdit: TAtlasCommitSplitMessageEdit;
    FData: TAtlasCommitSplitData;
    /// <summary>Gemeldete Nachrichten, z. B. „1=Text|“, und „done|“ nach dem Umbenennen.</summary>
    FCalls: string;
    /// <summary>Zeile ARow der Aufteilung zeigen.</summary>
    procedure ShowRow(ARow: Integer; AEditable: Boolean);
    /// <summary>Taste AKey im Textfeld; Ergebnis ist das Zeichen, das dort ankommt.</summary>
    function Press(AKey: Char): Char;
  public
    /// <summary>Textfeld mit Fenster und die Beispielaufteilung; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Gruppe und ihre Abhängigkeit zeigen die Nachricht, änderbar nur vor dem Anlegen.</summary>
    [Test]
    procedure GroupShowsMessage;
    /// <summary>Ein Block zeigt seine Zeilen, „Nicht aufnehmen“ nichts; beides lässt sich nicht ändern.</summary>
    [Test]
    procedure BlockShowsLines;
    /// <summary>Tippen meldet Gruppe und Text; Füllen meldet nichts.</summary>
    [Test]
    procedure TypingReportsWords;
    /// <summary>Kommt der getippte Text zurück, bleibt er mit seiner Leerzeile am Ende stehen.</summary>
    [Test]
    procedure SameTextIsKept;
    /// <summary>Umbenennen wählt die erste Zeile; Enter führt zurück und fügt nichts ein.</summary>
    [Test]
    procedure EnterEndsRenaming;
    /// <summary>In einer späteren Zeile und nach dem Umbenennen fügt Enter wie sonst eine Zeile ein.</summary>
    [Test]
    procedure EnterElsewhereInserts;
    /// <summary>Antwortet der Server während des Umbenennens, bleibt der Titel gewählt.</summary>
    [Test]
    procedure NewBodyKeepsRenaming;
    /// <summary>Antwortet der Server beim Tippen des Titels, bleibt das Leerzeichen am Zeilenende stehen und die
    /// Schreibmarke an ihrer Stelle.</summary>
    [Test]
    procedure NewBodyKeepsTypedSpace;
    /// <summary>Ein anderer Titel und eine andere Gruppe ersetzen auch die erste Zeile.</summary>
    [Test]
    procedure OtherTitleReplacesLine;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells.Tests;

const
  /// <summary>Zeilen der Beispielaufteilung: Gruppe „Zwei“, ihre Abhängigkeit, ihr erster Block, „Nicht aufnehmen“.
  /// </summary>
  cGroup = 2;
  cNeed = 3;
  cBlock = 4;
  cSkipped = 6;

{ TAtlasCommitSplitMessageEditTests }

procedure TAtlasCommitSplitMessageEditTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FCalls := '';
  FData := SampleSplit;
  FData.Groups[1].Message := 'Zwei'#10#10'- Los';
  FData.Blocks[1].Text := '+eins'#10'+zwei'#10;
  FForm := TForm.CreateNew(nil);
  FCaption := TLabel.Create(FForm);
  FCaption.Parent := FForm;
  FMemo := TMemo.Create(FForm);
  FMemo.Parent := FForm;
  FEdit := TAtlasCommitSplitMessageEdit.Create(FCaption, FMemo,
    procedure(AGroup: Integer; AText: string)
    begin
      FCalls := FCalls + Format('%d=%s|', [AGroup, AText.Replace(sLineBreak, '/')]);
    end,
    procedure
    begin
      FCalls := FCalls + 'done|';
    end);
  FForm.Show;
end;

procedure TAtlasCommitSplitMessageEditTests.TearDown;
begin
  FreeAndNil(FForm);
  ClearSplit(FData, FCalls, FLanguage);
end;

procedure TAtlasCommitSplitMessageEditTests.ShowRow(ARow: Integer; AEditable: Boolean);
begin
  FEdit.ShowRow(FData, TAtlasCommitSplitCells.Rows(FData, nil)[ARow], AEditable);
end;

function TAtlasCommitSplitMessageEditTests.Press(AKey: Char): Char;
begin
  Result := AKey;
  FMemo.OnKeyPress(FMemo, Result);
end;

procedure TAtlasCommitSplitMessageEditTests.GroupShowsMessage;
begin
  Assert.AreEqual('Nachricht', FCaption.Caption);
  Assert.IsTrue(FMemo.ReadOnly);
  ShowRow(cGroup, True);
  Assert.AreEqual('Nachricht zu Commit 2', FCaption.Caption);
  Assert.AreEqual('Zwei' + sLineBreak + sLineBreak + '- Los', FMemo.Text);
  Assert.IsFalse(FMemo.ReadOnly);
  ShowRow(cNeed, False);
  Assert.AreEqual('Nachricht zu Commit 2', FCaption.Caption);
  Assert.IsTrue(FMemo.ReadOnly);
end;

procedure TAtlasCommitSplitMessageEditTests.BlockShowsLines;
begin
  ShowRow(cBlock, True);
  Assert.AreEqual('Zeilen von Src/A.pas:88–90', FCaption.Caption);
  Assert.AreEqual('+eins' + sLineBreak + '+zwei', FMemo.Text);
  Assert.IsTrue(FMemo.ReadOnly);
  ShowRow(cSkipped, True);
  Assert.AreEqual('Nicht aufgenommen', FCaption.Caption);
  Assert.AreEqual('', FMemo.Text);
  Assert.IsTrue(FMemo.ReadOnly);
end;

procedure TAtlasCommitSplitMessageEditTests.TypingReportsWords;
begin
  ShowRow(cGroup, True);
  Assert.AreEqual('', FCalls);
  FMemo.Text := 'Zwei!' + sLineBreak + 'neu';
  Assert.AreEqual('1=Zwei!/neu|', FCalls);
  ShowRow(cBlock, True);
  Assert.AreEqual('1=Zwei!/neu|', FCalls);
end;

procedure TAtlasCommitSplitMessageEditTests.SameTextIsKept;
begin
  ShowRow(cGroup, True);
  FMemo.Text := 'Zwei' + sLineBreak;
  FData.Groups[1].Message := 'Zwei';
  ShowRow(cGroup, True);
  Assert.AreEqual('Zwei' + sLineBreak, FMemo.Text);
end;

procedure TAtlasCommitSplitMessageEditTests.EnterEndsRenaming;
begin
  ShowRow(cGroup, True);
  FEdit.EditTitle;
  Assert.AreEqual(0, Integer(FMemo.SelStart));
  Assert.AreEqual(4, Integer(FMemo.SelLength));
  Assert.AreEqual(Ord('x'), Ord(Press('x')));
  Assert.AreEqual(0, Ord(Press(#13)));
  Assert.AreEqual('done|', FCalls);
  Assert.AreEqual(13, Ord(Press(#13)));
  FEdit.EditTitle;
  Assert.AreEqual(0, Ord(Press(#27)));
  Assert.AreEqual('done|done|', FCalls);
end;

procedure TAtlasCommitSplitMessageEditTests.EnterElsewhereInserts;
begin
  ShowRow(cGroup, True);
  FEdit.EditTitle;
  FMemo.SelStart := Length('Zwei' + sLineBreak);
  Assert.AreEqual(13, Ord(Press(#13)));
  ShowRow(cBlock, True);
  FEdit.EditTitle;
  Assert.AreEqual(13, Ord(Press(#13)), 'Zeilen eines Blocks haben keinen Titel');
  Assert.AreEqual('', FCalls);
end;

procedure TAtlasCommitSplitMessageEditTests.NewBodyKeepsRenaming;
begin
  ShowRow(cGroup, True);
  FEdit.EditTitle;
  FData.Groups[1].Message := 'Zwei'#10#10'- Neu';
  ShowRow(cGroup, True);
  Assert.EndsWith('- Neu', FMemo.Text);
  Assert.AreEqual(4, Integer(FMemo.SelLength));
  Assert.AreEqual(0, Ord(Press(#13)));
  Assert.AreEqual('done|', FCalls);
end;

procedure TAtlasCommitSplitMessageEditTests.NewBodyKeepsTypedSpace;
begin
  ShowRow(cGroup, True);
  FEdit.EditTitle;
  FMemo.Text := 'Belege ';
  FMemo.SelStart := 7;
  FData.Groups[1].Message := 'Belege'#10#10'- Liste';
  ShowRow(cGroup, True);
  Assert.AreEqual('Belege ' + sLineBreak + sLineBreak + '- Liste', FMemo.Text);
  Assert.AreEqual(7, Integer(FMemo.SelStart));
  Assert.AreEqual('1=Belege |', FCalls);
end;

procedure TAtlasCommitSplitMessageEditTests.OtherTitleReplacesLine;
begin
  ShowRow(cGroup, True);
  FMemo.Text := 'Zwei ';
  FData.Groups[1].Message := 'Drei'#10#10'- Los';
  ShowRow(cGroup, True);
  Assert.AreEqual('Drei' + sLineBreak + sLineBreak + '- Los', FMemo.Text);
  FMemo.Text := 'Drei ' + sLineBreak + '- X';
  ShowRow(cGroup, False);
  Assert.AreEqual('Drei' + sLineBreak + sLineBreak + '- Los', FMemo.Text);
end;

end.
