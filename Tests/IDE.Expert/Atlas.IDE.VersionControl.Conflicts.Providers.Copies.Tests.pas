/// <summary>Tests für die Frage nach Dateien im Merge-Konflikt (#1892): wann eine Arbeitskopie gefragt wird und was bei
/// einem Fehler stehen bleibt.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Providers.Copies.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Tests von TAtlasConflictCopies mit einer nachgestellten Arbeitskopie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictCopiesTests = class
  private
    /// <summary>Prüfling.</summary>
    FCopies: IAtlasConflictCopies;
    /// <summary>Marke der Arbeitskopie.</summary>
    FMarker: string;
    /// <summary>Antwort auf die Frage nach Änderungen.</summary>
    FOutcome: TAtlasVcsOutcome;
    /// <summary>Dateien im Konflikt.</summary>
    FConflicted: TArray<string>;
    /// <summary>Wie oft die Arbeitskopie gefragt wurde.</summary>
    FAsked: Integer;
    /// <summary>Blick in einen Ordner der Arbeitskopie mit AKnown.</summary>
    function Look(const AKnown: TArray<TAtlasConflictCopy>; AForced: Boolean): TArray<TAtlasConflictCopy>;
  public
    /// <summary>Arbeitskopie mit einer Datei im Konflikt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Arbeitskopie frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zwei Ordner derselben Arbeitskopie: eine Frage; Ordner ohne Arbeitskopie zählen nicht.</summary>
    [Test]
    procedure AsksEveryWorkingCopyOnce;
    /// <summary>Gleiche Marke: keine Frage, die Dateien von vorhin; andere Marke oder erzwungen: neue Frage.</summary>
    [Test]
    procedure AsksOnlyAfterAChange;
    /// <summary>Die Marke für Konflikte zählt, nicht die für Branches: Die bleibt bei einem Merge stehen.</summary>
    [Test]
    procedure UsesTheMarkerForConflicts;
    /// <summary>Misslingt die Frage, bleiben die Dateien stehen, und der nächste Blick fragt noch einmal.</summary>
    [Test]
    procedure KeepsTheFilesAfterAFailure;
    /// <summary>Dateien mehrerer Arbeitskopien, jede einmal.</summary>
    [Test]
    procedure JoinsTheFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Conflicts.Providers.Copies,
  Atlas.IDE.VersionControl.Conflicts.Providers.Plan;

const
  /// <summary>Ordner in der Arbeitskopie.</summary>
  cRoot = 'C:\kopie';
  /// <summary>Ordner ohne Arbeitskopie.</summary>
  cOutside = 'C:\frei';

type
  /// <summary>Arbeitskopie, die Marke und Änderungen aus Methodenreferenzen nimmt.</summary>
  TFakeCopy = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsConflicts)
  private
    /// <summary>Antwort auf ConflictMarker.</summary>
    FOnMarker: TFunc<string>;
    /// <summary>Antwort auf die Frage nach Änderungen.</summary>
    FOnChanges: TFunc<TArray<TAtlasVcsChange>>;
    /// <summary>Ergebnis dieser Frage.</summary>
    FOnOutcome: TFunc<TAtlasVcsOutcome>;
  public
    /// <summary>AOnMarker, AOnChanges und AOnOutcome antworten bei jeder Frage neu.</summary>
    constructor Create(const AOnMarker: TFunc<string>; const AOnChanges: TFunc<TArray<TAtlasVcsChange>>;
      const AOnOutcome: TFunc<TAtlasVcsOutcome>);
    /// <summary>Git.</summary>
    function Kind: TAtlasVcsKind;
    /// <summary>Arbeitskopie cRoot.</summary>
    function WorkingCopy: TAtlasVcsWorkingCopy;
    /// <summary>Immer gleich, wie bei Git während eines Merges.</summary>
    function ChangeMarker: string;
    /// <summary>Änderungen und Ergebnis aus den Methodenreferenzen.</summary>
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <summary>Hier nie gerufen.</summary>
    function MarkResolved(const AFileName: string): TAtlasVcsOutcome;
    /// <summary>Marke aus der Methodenreferenz.</summary>
    function ConflictMarker: string;
  end;

  /// <summary>Dienst: unter cOutside keine Arbeitskopie, sonst FCopy.</summary>
  TFakeService = class(TAtlasNullVcsService, IAtlasVcsService)
  private
    /// <summary>Arbeitskopie zu cRoot.</summary>
    FCopy: IAtlasVersionControl;
  public
    /// <summary>ACopy gilt für jeden Ordner außer cOutside.</summary>
    constructor Create(const ACopy: IAtlasVersionControl);
    /// <summary>Arbeitskopie zu AFolder.</summary>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
  end;

{ TFakeCopy }

constructor TFakeCopy.Create(const AOnMarker: TFunc<string>; const AOnChanges: TFunc<TArray<TAtlasVcsChange>>;
  const AOnOutcome: TFunc<TAtlasVcsOutcome>);
begin
  inherited Create;
  FOnMarker := AOnMarker;
  FOnChanges := AOnChanges;
  FOnOutcome := AOnOutcome;
end;

function TFakeCopy.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TFakeCopy.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := TAtlasVcsWorkingCopy.Empty;
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := cRoot;
end;

function TFakeCopy.ChangeMarker: string;
begin
  Result := 'HEAD';
end;

function TFakeCopy.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := FOnChanges();
  Result := FOnOutcome();
end;

function TFakeCopy.MarkResolved(const AFileName: string): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeCopy.ConflictMarker: string;
begin
  Result := FOnMarker();
end;

{ TFakeService }

constructor TFakeService.Create(const ACopy: IAtlasVersionControl);
begin
  inherited Create;
  FCopy := ACopy;
end;

function TFakeService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := FCopy;
  if AFolder = cOutside then
  begin
    Result := TAtlasNullVersionControl.Create;
  end;
end;

/// <summary>AFiles als Änderungen im Konflikt, dazu eine gewöhnliche.</summary>
function ChangesOf(const AFiles: TArray<string>): TArray<TAtlasVcsChange>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFiles) + 1);
  Result[High(Result)].Path := cRoot + '\Andere.pas';
  Result[High(Result)].Kind := TAtlasVcsChangeKind.Modified;
  for mIndex := 0 to High(AFiles) do
  begin
    Result[mIndex].Path := AFiles[mIndex];
    Result[mIndex].Kind := TAtlasVcsChangeKind.Conflicted;
  end;
end;

{ TAtlasConflictCopiesTests }

procedure TAtlasConflictCopiesTests.Setup;
var
  mCopy: IAtlasVersionControl;
  mService: IAtlasVcsService;
begin
  FMarker := '1';
  FOutcome := TAtlasVcsOutcome.Ok;
  FConflicted := [cRoot + '\A.pas'];
  FAsked := 0;
  mCopy := TFakeCopy.Create(
    function: string
    begin
      Result := FMarker;
    end,
    function: TArray<TAtlasVcsChange>
    begin
      Inc(FAsked);
      Result := ChangesOf(FConflicted);
    end,
    function: TAtlasVcsOutcome
    begin
      Result := FOutcome;
    end);
  mService := TFakeService.Create(mCopy);
  FCopies := TAtlasConflictCopies.Create(mService, TAtlasConflictPlan.Create as IAtlasConflictPlan);
end;

procedure TAtlasConflictCopiesTests.TearDown;
begin
  FCopies := nil;
  FConflicted := nil;
  FMarker := '';
end;

function TAtlasConflictCopiesTests.Look(const AKnown: TArray<TAtlasConflictCopy>;
  AForced: Boolean): TArray<TAtlasConflictCopy>;
begin
  Result := FCopies.Look([cRoot + '\Projekt'], AKnown, AForced);
end;

procedure TAtlasConflictCopiesTests.AsksEveryWorkingCopyOnce;
var
  mLooked: TArray<TAtlasConflictCopy>;
begin
  mLooked := FCopies.Look([cOutside, cRoot + '\Projekt', cRoot + '\Tests'], nil, False);
  Assert.AreEqual(1, Integer(Length(mLooked)));
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(cRoot, mLooked[0].Root);
  Assert.AreEqual(cRoot + '\A.pas', string.Join(';', mLooked[0].Conflicted));
  Assert.IsFalse(FCopies.AnyFailed(mLooked));
end;

procedure TAtlasConflictCopiesTests.AsksOnlyAfterAChange;
var
  mFirst, mSecond: TArray<TAtlasConflictCopy>;
begin
  mFirst := Look(nil, False);
  FConflicted := nil;
  mSecond := Look(mFirst, False);
  Assert.AreEqual(1, FAsked, 'gleiche Marke');
  Assert.AreEqual(cRoot + '\A.pas', string.Join(';', FCopies.Files(mSecond)));
  Assert.AreEqual(0, Integer(Length(FCopies.Files(Look(mSecond, True)))), 'erzwungen');
  Assert.AreEqual(2, FAsked);
end;

procedure TAtlasConflictCopiesTests.UsesTheMarkerForConflicts;
var
  mLooked: TArray<TAtlasConflictCopy>;
begin
  FConflicted := nil;
  mLooked := Look(nil, False);
  // Merge bei offener IDE: HEAD steht noch, nur der Index ist neu.
  FMarker := '2';
  FConflicted := [cRoot + '\B.pas'];
  Assert.AreEqual(cRoot + '\B.pas', string.Join(';', FCopies.Files(Look(mLooked, False))));
end;

procedure TAtlasConflictCopiesTests.KeepsTheFilesAfterAFailure;
var
  mLooked: TArray<TAtlasConflictCopy>;
begin
  mLooked := Look(nil, False);
  FMarker := '2';
  FConflicted := nil;
  FOutcome := TAtlasVcsOutcome.Failed;
  mLooked := Look(mLooked, False);
  Assert.IsTrue(FCopies.AnyFailed(mLooked));
  Assert.AreEqual(cRoot + '\A.pas', string.Join(';', FCopies.Files(mLooked)), 'Stand davor');
  FOutcome := TAtlasVcsOutcome.Ok;
  mLooked := Look(mLooked, False);
  Assert.AreEqual(3, FAsked, 'fragt trotz gleicher Marke noch einmal');
  Assert.IsFalse(FCopies.AnyFailed(mLooked));
  Assert.AreEqual(0, Integer(Length(FCopies.Files(mLooked))));
end;

procedure TAtlasConflictCopiesTests.JoinsTheFiles;
var
  mCopies: TArray<TAtlasConflictCopy>;
begin
  mCopies := Look(nil, False) + Look(nil, False);
  mCopies[1].Conflicted := [cRoot.ToUpper + '\a.pas', 'D:\x\B.pas'];
  Assert.AreEqual(cRoot + '\A.pas;D:\x\B.pas', string.Join(';', FCopies.Files(mCopies)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictCopiesTests);

end.
