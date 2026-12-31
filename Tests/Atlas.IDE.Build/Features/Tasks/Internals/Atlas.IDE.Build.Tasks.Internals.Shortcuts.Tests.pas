unit Atlas.IDE.Build.Tasks.Internals.Shortcuts.Tests;

// Tests für Tasten und Statuszeilen der Projektaufgaben (#900): Bindung nur für Aufgaben mit key, die Taste
// startet die Aufgabe nach Namen, ein Klick auf die Statuszeile nur, solange der Läufer lebt; Update und Clear.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskShortcutsTests = class
  private
    FRuns: string;
    FAlive: Boolean;
    FBound: TArray<string>;
    FActions: TArray<TProc>;
    FBindNil: Boolean;
    function Tasks: TAtlasTaskDefinitions;
    function BindKey: TAtlasTaskBindKey;
    function Run: TProc<string>;
    function Alive: TFunc<Boolean>;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Nur Aufgaben mit key bekommen eine Taste; sie startet die Aufgabe nach Namen.</summary>
    [Test]
    procedure KeyBindsOnlyTasksWithKeyAndRunsByName;
    /// <summary>Ohne Binder (nil) entstehen nur Statuszeilen, keine Tasten.</summary>
    [Test]
    procedure WithoutBinderOnlyStatusLines;
    /// <summary>Gibt der Binder nil zurück (Konflikt), bleibt die Statuszeile trotzdem.</summary>
    [Test]
    procedure RefusedBindingKeepsStatusLine;
    /// <summary>Ein Klick auf die Statuszeile startet die Aufgabe nur, solange der Läufer lebt.</summary>
    [Test]
    procedure StatusClickRunsOnlyWhileAlive;
    /// <summary>Update setzt Text, Zustand und Kurzfassung der passenden Zeile, ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure UpdateChangesMatchingLineOnly;
    /// <summary>Clear und Rebuild entfernen die alten Statuszeilen aus der Ablage.</summary>
    [Test]
    procedure ClearRemovesStatusLines;
    /// <summary>Die Bindungen gehören den Kurzbefehlen: Rebuild, Clear und Free geben sie frei.</summary>
    [Test]
    procedure BindingsAreOwnedAndFreed;
    /// <summary>Nach Clear erreicht eine noch gehaltene Statuszeile die Aufgabe nicht mehr (Detach).</summary>
    [Test]
    procedure ClearedLineNoLongerRuns;
    /// <summary>Die Zeilen folgen der Reihenfolge der Aufgaben; Free entfernt sie aus der Ablage.</summary>
    [Test]
    procedure LinesKeepTaskOrderAndFreeRemovesThem;
  end;

implementation

uses
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Build.Tasks.Internals.Shortcuts;

type
  /// <summary>Bindung, die ihre Freigabe zählt.</summary>
  TCountedBinding = class
  public
    class var Freed: Integer;
    destructor Destroy; override;
  end;

destructor TCountedBinding.Destroy;
begin
  Inc(Freed);
  inherited Destroy;
end;

{ TAtlasTaskShortcutsTests }

procedure TAtlasTaskShortcutsTests.SetUp;
begin
  FRuns := '';
  FAlive := True;
  FBound := nil;
  FActions := nil;
  FBindNil := False;
  TCountedBinding.Freed := 0;
end;

procedure TAtlasTaskShortcutsTests.TearDown;
begin
  FActions := nil;
  FBound := nil;
  FRuns := '';
end;

function TAtlasTaskShortcutsTests.Tasks: TAtlasTaskDefinitions;
begin
  SetLength(Result, 2);
  Result[0] := Default(TAtlasTaskDefinition);
  Result[0].Name := 'Lint';
  Result[0].Key := $4C;
  Result[1] := Default(TAtlasTaskDefinition);
  Result[1].Name := 'Test';
end;

function TAtlasTaskShortcutsTests.BindKey: TAtlasTaskBindKey;
begin
  Result :=
    function(const AId, AWhat: string; AKey: Word; const AAction: TProc): TObject
    begin
      FBound := FBound + [AId + '=' + IntToStr(AKey)];
      FActions := FActions + [AAction];
      if FBindNil then
      begin
        Result := nil;
      end
      else
      begin
        Result := TCountedBinding.Create;
      end;
    end;
end;

function TAtlasTaskShortcutsTests.Run: TProc<string>;
begin
  Result :=
    procedure(AName: string)
    begin
      FRuns := FRuns + AName + ';';
    end;
end;

function TAtlasTaskShortcutsTests.Alive: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := FAlive;
    end;
end;

procedure TAtlasTaskShortcutsTests.KeyBindsOnlyTasksWithKeyAndRunsByName;
var
  mShortcuts: TAtlasTaskShortcuts;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(BindKey());
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    Assert.AreEqual(1, Integer(Length(FBound)), 'nur Lint hat key');
    Assert.AreEqual('Atlas.Task0=76', FBound[0]);
    FActions[0]();
    Assert.AreEqual('Lint;', FRuns);
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.WithoutBinderOnlyStatusLines;
var
  mShortcuts: TAtlasTaskShortcuts;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(nil);
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    Assert.AreEqual(0, Integer(Length(FBound)));
    Assert.IsNotNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint')));
    Assert.IsNotNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Test')));
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.RefusedBindingKeepsStatusLine;
var
  mShortcuts: TAtlasTaskShortcuts;
begin
  FBindNil := True;
  mShortcuts := TAtlasTaskShortcuts.Create(BindKey());
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    Assert.AreEqual(1, Integer(Length(FBound)), 'gefragt');
    Assert.IsNotNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint')));
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.StatusClickRunsOnlyWhileAlive;
var
  mShortcuts: TAtlasTaskShortcuts;
  mItem: IAtlasStatusItem;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(nil);
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    mItem := TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Test'));
    Assert.IsTrue(mItem.HasAction);
    mItem.Execute;
    Assert.AreEqual('Test;', FRuns);
    FAlive := False;
    mItem.Execute;
    Assert.AreEqual('Test;', FRuns, 'Läufer fort: nichts');
    mItem := nil;
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.UpdateChangesMatchingLineOnly;
var
  mShortcuts: TAtlasTaskShortcuts;
  mLint, mTest: IAtlasStatusItem;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(nil);
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    mShortcuts.Update('LINT', 'Lint: 2 Befunde', TAtlasStatusState.Yellow, '2');
    mLint := TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint'));
    mTest := TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Test'));
    Assert.AreEqual('Lint: 2 Befunde', mLint.Text, 'Name ohne Groß-/Kleinschreibung');
    Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mLint.State));
    // Kachel: Name als Kurzform, ABrief als Zusatz rechts.
    Assert.AreEqual('LINT', (mLint as IAtlasStatusBrief).Brief);
    Assert.AreEqual('2', (mLint as IAtlasStatusBrief).Detail);
    Assert.AreEqual('', mTest.Text, 'andere Zeile unverändert');
    mLint := nil;
    mTest := nil;
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.ClearRemovesStatusLines;
var
  mShortcuts: TAtlasTaskShortcuts;
  mOnlyTest: TAtlasTaskDefinitions;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(nil);
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    mOnlyTest := Copy(Tasks, 1, 1);
    mShortcuts.Rebuild(mOnlyTest, Run(), Alive());
    Assert.IsNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint')), 'Rebuild räumt');
    Assert.IsNotNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Test')));
    mShortcuts.Clear;
    Assert.IsNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Test')), 'Clear räumt');
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.BindingsAreOwnedAndFreed;
var
  mShortcuts: TAtlasTaskShortcuts;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(BindKey());
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    Assert.AreEqual(0, TCountedBinding.Freed);
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    Assert.AreEqual(1, TCountedBinding.Freed, 'Rebuild gibt die alte Bindung frei');
    mShortcuts.Clear;
    Assert.AreEqual(2, TCountedBinding.Freed, 'Clear');
    mShortcuts.Rebuild(Tasks, Run(), Alive());
  finally
    mShortcuts.Free;
  end;
  Assert.AreEqual(3, TCountedBinding.Freed, 'Free');
end;

procedure TAtlasTaskShortcutsTests.ClearedLineNoLongerRuns;
var
  mShortcuts: TAtlasTaskShortcuts;
  mItem: IAtlasStatusItem;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(nil);
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    mItem := TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint'));
    mShortcuts.Clear;
    Assert.IsFalse(mItem.HasAction, 'abgekoppelt');
    mItem.Execute;
    Assert.AreEqual('', FRuns);
    mItem := nil;
  finally
    mShortcuts.Free;
  end;
end;

procedure TAtlasTaskShortcutsTests.LinesKeepTaskOrderAndFreeRemovesThem;
var
  mShortcuts: TAtlasTaskShortcuts;
  mLint, mTest: IAtlasStatusItem;
begin
  mShortcuts := TAtlasTaskShortcuts.Create(nil);
  try
    mShortcuts.Rebuild(Tasks, Run(), Alive());
    mLint := TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint'));
    mTest := TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Test'));
    Assert.AreEqual(mLint.Order + 1, mTest.Order, 'Reihenfolge der Aufgaben');
    Assert.IsTrue(mLint.Order > 0);
    mLint := nil;
    mTest := nil;
  finally
    mShortcuts.Free;
  end;
  Assert.IsNull(TAtlasStatusRegistry.Default.Find(TAtlasTaskShortcuts.StatusId('Lint')), 'Free räumt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskShortcutsTests);

end.
