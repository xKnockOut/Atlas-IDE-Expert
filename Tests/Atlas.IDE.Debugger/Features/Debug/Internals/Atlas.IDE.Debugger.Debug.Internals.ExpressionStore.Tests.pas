unit Atlas.IDE.Debugger.Debug.Internals.ExpressionStore.Tests;

// Tests für den Verlauf je Projekt mit seiner Datei: einmal laden, nach Änderungen schreiben, gesperrte Datei,
// Ersetzen. Die Datei ist eine Fälschung, die Text und Zugriffe merkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Gefälschte Datei: Inhalt, Zahl der Zugriffe und Sperre.</summary>
  TAtlasUserFileFake = class(TInterfacedObject, IAtlasDebugUserFile)
  public
    /// <summary>Inhalt der Datei; '' wie ohne Datei.</summary>
    Text: string;
    /// <summary>Beim Laden gesperrt.</summary>
    Locked: Boolean;
    /// <summary>Name der Ablage beim letzten Zugriff.</summary>
    What: string;
    Loads: Integer;
    Saves: Integer;
    procedure Load(const AWhat: string; const ARead: TAtlasDebugFileRead);
    function Writable: Boolean;
    procedure Save(const AWhat, AText: string);
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasExpressionStoreTests = class
  private
    FFake: TAtlasUserFileFake;
    FFile: IAtlasDebugUserFile;
    FStore: IAtlasExpressionStore;
    /// <summary>Einträge von AProject, durch Komma getrennt.</summary>
    function Items(const AProject: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadsOnlyOnce;
    [Test]
    procedure ItemsDoNotLoad;
    [Test]
    procedure WritesAfterEachChange;
    [Test]
    procedure KeepsLockedFile;
    [Test]
    procedure ReplacesOneProject;
    [Test]
    procedure RespectsTheLimit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Internals.ExpressionStore;

const
  cProject = 'C:\P\Kunde.dproj';
  cOther = 'C:\P\Haupt.dproj';

/// <summary>Dateitext eines Verlaufs von cProject mit AItems (ältester zuerst).</summary>
function TextOf(const AItems: TArray<string>): string;
var
  mHistory: IAtlasExpressionHistory;
  mItem: string;
begin
  mHistory := TAtlasExpressionHistory.Create(3);
  for mItem in AItems do
  begin
    mHistory.Add(cProject, mItem);
  end;
  Result := mHistory.ToText;
end;

{ TAtlasUserFileFake }

procedure TAtlasUserFileFake.Load(const AWhat: string; const ARead: TAtlasDebugFileRead);
begin
  Inc(Loads);
  What := AWhat;
  if (Text <> '') and not Locked then
  begin
    ARead(Text);
  end;
end;

function TAtlasUserFileFake.Writable: Boolean;
begin
  Result := (Loads > 0) and not Locked;
end;

procedure TAtlasUserFileFake.Save(const AWhat, AText: string);
begin
  Inc(Saves);
  What := AWhat;
  Text := AText;
end;

{ TAtlasExpressionStoreTests }

function TAtlasExpressionStoreTests.Items(const AProject: string): string;
begin
  Result := string.Join(',', FStore.Items(AProject));
end;

procedure TAtlasExpressionStoreTests.Setup;
begin
  FFake := TAtlasUserFileFake.Create;
  FFile := FFake;
  FStore := TAtlasExpressionStore.Create(FFile, 'Verlauf', 3);
end;

procedure TAtlasExpressionStoreTests.TearDown;
begin
  FStore := nil;
  FFile := nil;
  FFake := nil;
end;

procedure TAtlasExpressionStoreTests.LoadsOnlyOnce;
begin
  FFake.Text := TextOf(['A', 'B']);
  FStore.Load;
  FStore.Load;
  FStore.Add(cProject, 'C');
  Assert.AreEqual(1, FFake.Loads);
  Assert.AreEqual('Verlauf', FFake.What);
  Assert.AreEqual('C,B,A', Items(cProject));
end;

procedure TAtlasExpressionStoreTests.ItemsDoNotLoad;
begin
  FFake.Text := TextOf(['A']);
  Assert.AreEqual('', Items(cProject));
  Assert.AreEqual(0, FFake.Loads);
end;

procedure TAtlasExpressionStoreTests.WritesAfterEachChange;
begin
  FFake.Text := TextOf(['A']);
  // Add lädt vorher: Sonst gingen die gespeicherten verloren.
  FStore.Add(cProject, 'B');
  Assert.AreEqual(1, FFake.Saves);
  Assert.AreEqual(TextOf(['A', 'B']), FFake.Text);
  FStore.Add(cProject, 'B');
  Assert.AreEqual(1, FFake.Saves, 'Ohne Änderung bleibt die Datei');
  FStore.Remove(cProject, 'A');
  Assert.AreEqual(TextOf(['B']), FFake.Text);
  FStore.Remove(cProject, 'fehlt');
  Assert.AreEqual(2, FFake.Saves);
end;

procedure TAtlasExpressionStoreTests.KeepsLockedFile;
begin
  FFake.Text := TextOf(['A']);
  FFake.Locked := True;
  FStore.Add(cProject, 'B');
  FStore.Replace(cProject, ['C']);
  FStore.Remove(cProject, 'C');
  Assert.AreEqual(0, FFake.Saves);
  Assert.AreEqual(TextOf(['A']), FFake.Text);
end;

procedure TAtlasExpressionStoreTests.ReplacesOneProject;
begin
  FFake.Text := TextOf(['A', 'B']);
  FStore.Add(cOther, 'X');
  FStore.Replace(cProject, ['alt', 'neu']);
  Assert.AreEqual('neu,alt', Items(cProject));
  Assert.AreEqual('X', Items(cOther));
  Assert.AreEqual(2, FFake.Saves);
end;

procedure TAtlasExpressionStoreTests.RespectsTheLimit;
begin
  FStore.Replace(cProject, ['1', '2', '3', '4']);
  Assert.AreEqual('4,3,2', Items(cProject));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExpressionStoreTests);

end.
