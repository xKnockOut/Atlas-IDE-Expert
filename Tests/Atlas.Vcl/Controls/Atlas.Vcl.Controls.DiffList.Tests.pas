/// <summary>Liste mit einem Zeilenvergleich (#2055): Einträge, Sprung zu Änderungen, Zeile im neuen Stand, Kopieren.
/// </summary>
unit Atlas.Vcl.Controls.DiffList.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Vcl.Controls.DiffList;

type
  /// <summary>TAtlasDiffList in einem Formular.</summary>
  [TestFixture]
  TAtlasDiffListTests = class
  private
    FForm: TForm;
    FList: TAtlasDiffList;
    /// <summary>Beispiel: gleich, entfallen, neu, gleich, Lücke, gleich, neu.</summary>
    function Sample: TArray<TAtlasDiffLine>;
  public
    /// <summary>Liste mit Fenster.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Formular samt Liste freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nummern rechtsbündig, dann Zeichen und Text; Tabs als Leerzeichen.</summary>
    [Test]
    procedure ItemsShowNumbersAndMarks;
    /// <summary>Vor dem Fenster gesetzte Zeilen erscheinen mit ihm.</summary>
    [Test]
    procedure LinesWaitForWindow;
    /// <summary>F7 und F8 springen von Block zu Block, nicht von Zeile zu Zeile.</summary>
    [Test]
    procedure StepGoesFromBlockToBlock;
    /// <summary>Eine entfallene Zeile führt zur nächsten, die es noch gibt.</summary>
    [Test]
    procedure NewLineOfRemovedLine;
    /// <summary>Kopiert werden die gewählten Zeilen mit Zeichen, ohne Nummern.</summary>
    [Test]
    procedure SelectedTextHasMarks;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasDiffListTests }

function TAtlasDiffListTests.Sample: TArray<TAtlasDiffLine>;
begin
  Result := TArray<TAtlasDiffLine>.Create(
    TAtlasDiffLine.Create(TAtlasDiffMark.Same, 8, 9, 'begin'),
    TAtlasDiffLine.Create(TAtlasDiffMark.Removed, 9, 0, #9'Alt;'),
    TAtlasDiffLine.Create(TAtlasDiffMark.Added, 0, 10, #9'Neu;'),
    TAtlasDiffLine.Create(TAtlasDiffMark.Same, 10, 11, 'end;'),
    TAtlasDiffLine.Create(TAtlasDiffMark.Gap, 0, 0, ''),
    TAtlasDiffLine.Create(TAtlasDiffMark.Same, 40, 41, 'end.'),
    TAtlasDiffLine.Create(TAtlasDiffMark.Added, 0, 42, '// Ende'));
end;

procedure TAtlasDiffListTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FList := TAtlasDiffList.Create(FForm);
  FList.Parent := FForm;
  FList.HandleNeeded;
end;

procedure TAtlasDiffListTests.TearDown;
begin
  FList := nil;
  FreeAndNil(FForm);
end;

procedure TAtlasDiffListTests.ItemsShowNumbersAndMarks;
begin
  FList.ShowLines(Sample);
  Assert.AreEqual<Integer>(7, FList.Items.Count);
  Assert.AreEqual(' 8  9   begin', FList.Items[0]);
  Assert.AreEqual(' 9    -   Alt;', FList.Items[1]);
  Assert.AreEqual('   10 +   Neu;', FList.Items[2]);
  Assert.AreEqual('      … ', FList.Items[4]);
  FList.ShowLines(nil);
  Assert.AreEqual<Integer>(0, FList.Items.Count);
end;

procedure TAtlasDiffListTests.LinesWaitForWindow;
var
  mList: TAtlasDiffList;
begin
  mList := TAtlasDiffList.Create(FForm);
  mList.ShowLines(Sample);
  Assert.AreEqual(0, mList.NewLine, 'ohne Fenster keine Zeile');
  Assert.IsFalse(mList.Step(1), 'ohne Fenster kein Sprung');
  mList.Parent := FForm;
  mList.HandleNeeded;
  Assert.AreEqual<Integer>(7, mList.Items.Count);
end;

procedure TAtlasDiffListTests.StepGoesFromBlockToBlock;
begin
  FList.ShowLines(Sample);
  Assert.IsTrue(FList.Step(1));
  Assert.AreEqual(1, FList.ItemIndex);
  Assert.IsTrue(FList.Step(1));
  Assert.AreEqual(6, FList.ItemIndex);
  Assert.IsFalse(FList.Step(1), 'dahinter nichts');
  Assert.AreEqual(6, FList.ItemIndex, 'bleibt stehen');
  Assert.IsTrue(FList.Step(-1));
  Assert.AreEqual(1, FList.ItemIndex, 'Anfang des Blocks, nicht sein Ende');
end;

procedure TAtlasDiffListTests.NewLineOfRemovedLine;
begin
  FList.ShowLines(Sample);
  Assert.AreEqual(0, FList.NewLine, 'ohne Auswahl');
  FList.ItemIndex := 1;
  FList.Selected[1] := True;
  Assert.AreEqual(10, FList.NewLine);
  FList.ShowLines(TArray<TAtlasDiffLine>.Create(TAtlasDiffLine.Create(TAtlasDiffMark.Same, 1, 1, 'a'),
    TAtlasDiffLine.Create(TAtlasDiffMark.Removed, 2, 0, 'b')));
  FList.ItemIndex := 1;
  FList.Selected[1] := True;
  Assert.AreEqual(1, FList.NewLine, 'dahinter nichts: die davor');
end;

procedure TAtlasDiffListTests.SelectedTextHasMarks;
begin
  FList.ShowLines(Sample);
  Assert.AreEqual('', FList.SelectedText);
  FList.Selected[1] := True;
  FList.Selected[2] := True;
  Assert.AreEqual('- '#9'Alt;' + sLineBreak + '+ '#9'Neu;' + sLineBreak, FList.SelectedText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDiffListTests);

end.
