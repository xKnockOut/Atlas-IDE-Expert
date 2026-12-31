unit Atlas.IDE.Build.PackageReload.Providers.Reload.Tests;

// Design-Packages neu laden (#534): Der Ablauf entlädt ein installiertes Package vor dem Build und lädt es danach
// wieder, fragt bei offenen Formularen, lässt Atlas selbst aus und läuft ohne Benutzer nie in eine Frage.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.PackageReload.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPackageReloadRunTests = class
  private
    FReload: IAtlasPackageReload;
    FLoaded: TArray<Boolean>;
    FIde: TArray<Boolean>;
    FForms: TArray<TAtlasPackageReloadForm>;
    FClosed: TArray<string>;
    FMessages: TArray<string>;
    FAsked: Integer;
    FAnswer: Boolean;
    FCloseWorks: Boolean;
    FUnloadWorks: Boolean;
    procedure Reset;
    function Services: TAtlasPackageReloadServices;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnloadsBeforeAndReloadsAfterSuccess;
    [Test]
    procedure ReloadsAfterFailedBuildWithOldVersion;
    [Test]
    procedure IgnoresOtherOutputsAndUnknownPackages;
    [Test]
    procedure IgnoresIdePackagesAndUnloadedOnes;
    [Test]
    procedure AsksAndClosesFormsOnYes;
    [Test]
    procedure NoAnswerSkipsTheSwap;
    [Test]
    procedure JobWithoutUserNeverAsks;
    [Test]
    procedure FormThatStaysOpenSkipsTheSwap;
    [Test]
    procedure UnloadFailureIsReported;
    [Test]
    procedure AtlasItselfOnlyGetsOneNote;
    [Test]
    procedure FinishReloadsWhatIsStillUnloaded;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Providers.View,
  Atlas.IDE.Build.PackageReload.Hosting.Texts,
  Atlas.IDE.Build.PackageReload.Providers.Reload;

const
  cFiles: array[0..2] of string = ('C:\p\Tools.bpl', 'C:\p\Atlas.IDE.Base.bpl', 'C:\p\Vcl.bpl');

function Has(const AList: TArray<string>; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or (Pos(AText, mItem) > 0);
  end;
end;

procedure TAtlasPackageReloadRunTests.Reset;
begin
  FLoaded := TArray<Boolean>.Create(True, True, True);
  FIde := TArray<Boolean>.Create(False, False, True);
  FForms := nil;
  FClosed := nil;
  FMessages := nil;
  FAsked := 0;
  FAnswer := True;
  FCloseWorks := True;
  FUnloadWorks := True;
  FReload := TAtlasPackageReload.Create(Services);
end;

procedure TAtlasPackageReloadRunTests.SetUp;
begin
  Reset;
end;

procedure TAtlasPackageReloadRunTests.TearDown;
begin
  FReload.Finish;
  FReload := nil;
  FLoaded := nil;
  FIde := nil;
  FForms := nil;
  FClosed := nil;
  FMessages := nil;
end;

function TAtlasPackageReloadRunTests.Services: TAtlasPackageReloadServices;
begin
  Result := Default(TAtlasPackageReloadServices);
  Result.Logic := TAtlasPackageReloadView.Create;
  Result.Files := function: TArray<string>
    var
      mIndex: Integer;
    begin
      Result := nil;
      for mIndex := 0 to High(cFiles) do
      begin
        Result := Result + [cFiles[mIndex]];
      end;
    end;
  Result.Describe := function(AIndex: Integer; out AInfo: TAtlasPackageReloadInfo): Boolean
    begin
      AInfo := Default(TAtlasPackageReloadInfo);
      AInfo.Loaded := FLoaded[AIndex];
      AInfo.IdePackage := FIde[AIndex];
      AInfo.Components := TArray<string>.Create('TToolGrid');
      Result := True;
    end;
  Result.Forms := function: TArray<TAtlasPackageReloadForm>
    begin
      Result := FForms;
    end;
  Result.CloseForm := function(const AFormFile: string): Boolean
    begin
      Result := FCloseWorks;
      if Result then
      begin
        FClosed := FClosed + [AFormFile];
      end;
    end;
  Result.SetLoaded := function(AIndex: Integer; ALoaded: Boolean): Boolean
    begin
      Result := FUnloadWorks or ALoaded;
      if Result then
      begin
        FLoaded[AIndex] := ALoaded;
      end;
    end;
  Result.Ask := function(const APackage: string; const AForms: TArray<string>): Boolean
    begin
      Inc(FAsked);
      Result := FAnswer;
    end;
  Result.Message := procedure(const AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
  Result.NoteText :=
    function(ANote: TAtlasPackageReloadNote): string
    begin
      Result := TAtlasPackageReloadStrings.NoteText(ANote);
    end;
end;

procedure TAtlasPackageReloadRunTests.UnloadsBeforeAndReloadsAfterSuccess;
begin
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.IsFalse(FLoaded[0]);
  Assert.AreEqual(1, FReload.Unloaded);
  FReload.After('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, FReload.Unloaded);
  Assert.IsTrue(Has(FMessages, 'Tools.bpl'));
  Assert.AreEqual(0, FAsked);
end;

procedure TAtlasPackageReloadRunTests.ReloadsAfterFailedBuildWithOldVersion;
begin
  FReload.Before('D:\out\Tools.bpl', True);
  FReload.After('D:\out\Tools.bpl', False);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(1, Integer(Length(FMessages)));
end;

procedure TAtlasPackageReloadRunTests.IgnoresOtherOutputsAndUnknownPackages;
begin
  FReload.Before('D:\out\App.exe', True);
  FReload.Before('D:\out\Unknown.bpl', True);
  FReload.After('D:\out\Unknown.bpl', True);
  Assert.IsTrue(FLoaded[0] and FLoaded[1] and FLoaded[2]);
  Assert.AreEqual(0, FReload.Unloaded);
  Assert.AreEqual(0, Integer(Length(FMessages)));
end;

procedure TAtlasPackageReloadRunTests.IgnoresIdePackagesAndUnloadedOnes;
begin
  FReload.Before('D:\out\Vcl.bpl', True);
  Assert.IsTrue(FLoaded[2]);
  FLoaded[0] := False;
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.AreEqual(0, FReload.Unloaded);
  FReload.After('D:\out\Tools.bpl', True);
  Assert.IsFalse(FLoaded[0], 'Ein Package, das der Dienst nicht entladen hat, bleibt unberührt.');
end;

procedure TAtlasPackageReloadRunTests.AsksAndClosesFormsOnYes;
begin
  SetLength(FForms, 2);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FForms[1].Name := 'B.dfm';
  FForms[1].Classes := TArray<string>.Create('TButton');
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(1, Integer(Length(FClosed)));
  Assert.AreEqual('A.dfm', FClosed[0]);
  Assert.IsFalse(FLoaded[0]);
end;

procedure TAtlasPackageReloadRunTests.NoAnswerSkipsTheSwap;
begin
  SetLength(FForms, 1);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FAnswer := False;
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, Integer(Length(FClosed)));
  Assert.IsTrue(Has(FMessages, 'A.dfm'));
end;

procedure TAtlasPackageReloadRunTests.JobWithoutUserNeverAsks;
begin
  SetLength(FForms, 1);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FReload.Before('D:\out\Tools.bpl', False);
  Assert.AreEqual(0, FAsked);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, Integer(Length(FClosed)));
end;

procedure TAtlasPackageReloadRunTests.FormThatStaysOpenSkipsTheSwap;
begin
  SetLength(FForms, 1);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FCloseWorks := False;
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, FReload.Unloaded);
  Assert.IsTrue(Has(FMessages, 'A.dfm'));
end;

procedure TAtlasPackageReloadRunTests.UnloadFailureIsReported;
begin
  FUnloadWorks := False;
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, FReload.Unloaded);
  Assert.IsTrue(Has(FMessages, 'Tools.bpl'));
end;

procedure TAtlasPackageReloadRunTests.AtlasItselfOnlyGetsOneNote;
begin
  FReload.Before('D:\out\Atlas.IDE.Base.bpl', True);
  Assert.IsTrue(FLoaded[1]);
  FReload.After('D:\out\Atlas.IDE.Base.bpl', False);
  Assert.AreEqual(0, Integer(Length(FMessages)));
  FReload.After('D:\out\Atlas.IDE.Base.bpl', True);
  FReload.After('D:\out\Atlas.IDE.Base.bpl', True);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.IsTrue(FLoaded[1]);
end;

procedure TAtlasPackageReloadRunTests.FinishReloadsWhatIsStillUnloaded;
begin
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.IsFalse(FLoaded[0]);
  FReload.Finish;
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, FReload.Unloaded);
  FReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0], 'Nach dem Anhalten wird nichts mehr entladen.');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageReloadRunTests);

end.
