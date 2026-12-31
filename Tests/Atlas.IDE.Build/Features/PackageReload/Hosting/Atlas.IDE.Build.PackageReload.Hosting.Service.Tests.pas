unit Atlas.IDE.Build.PackageReload.Hosting.Service.Tests;

// Design-Packages neu laden (#534): Der Dienst entlädt ein installiertes Package vor dem Build und lädt es danach
// wieder, fragt bei offenen Formularen, lässt Atlas selbst aus und läuft ohne Benutzer nie in eine Frage.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.PackageReload.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPackageReloadServiceTests = class
  private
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
    procedure UninstallReloadsWhatIsStillUnloaded;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Providers.View,
  Atlas.IDE.Build.PackageReload.Hosting.Service;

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

procedure TAtlasPackageReloadServiceTests.Reset;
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
  TAtlasIdePackageReload.Install(Services);
end;

procedure TAtlasPackageReloadServiceTests.SetUp;
begin
  Reset;
end;

procedure TAtlasPackageReloadServiceTests.TearDown;
begin
  TAtlasIdePackageReload.Uninstall;
  FLoaded := nil;
  FIde := nil;
  FForms := nil;
  FClosed := nil;
  FMessages := nil;
end;

function TAtlasPackageReloadServiceTests.Services: TAtlasPackageReloadServices;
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
end;

procedure TAtlasPackageReloadServiceTests.UnloadsBeforeAndReloadsAfterSuccess;
begin
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.IsFalse(FLoaded[0]);
  Assert.AreEqual(1, TAtlasIdePackageReload.Unloaded);
  TAtlasIdePackageReload.After('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, TAtlasIdePackageReload.Unloaded);
  Assert.IsTrue(Has(FMessages, 'Tools.bpl'));
  Assert.AreEqual(0, FAsked);
end;

procedure TAtlasPackageReloadServiceTests.ReloadsAfterFailedBuildWithOldVersion;
begin
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  TAtlasIdePackageReload.After('D:\out\Tools.bpl', False);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(1, Integer(Length(FMessages)));
end;

procedure TAtlasPackageReloadServiceTests.IgnoresOtherOutputsAndUnknownPackages;
begin
  TAtlasIdePackageReload.Before('D:\out\App.exe', True);
  TAtlasIdePackageReload.Before('D:\out\Unknown.bpl', True);
  TAtlasIdePackageReload.After('D:\out\Unknown.bpl', True);
  Assert.IsTrue(FLoaded[0] and FLoaded[1] and FLoaded[2]);
  Assert.AreEqual(0, TAtlasIdePackageReload.Unloaded);
  Assert.AreEqual(0, Integer(Length(FMessages)));
end;

procedure TAtlasPackageReloadServiceTests.IgnoresIdePackagesAndUnloadedOnes;
begin
  TAtlasIdePackageReload.Before('D:\out\Vcl.bpl', True);
  Assert.IsTrue(FLoaded[2]);
  FLoaded[0] := False;
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.AreEqual(0, TAtlasIdePackageReload.Unloaded);
  TAtlasIdePackageReload.After('D:\out\Tools.bpl', True);
  Assert.IsFalse(FLoaded[0], 'Ein Package, das der Dienst nicht entladen hat, bleibt unberührt.');
end;

procedure TAtlasPackageReloadServiceTests.AsksAndClosesFormsOnYes;
begin
  SetLength(FForms, 2);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FForms[1].Name := 'B.dfm';
  FForms[1].Classes := TArray<string>.Create('TButton');
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(1, Integer(Length(FClosed)));
  Assert.AreEqual('A.dfm', FClosed[0]);
  Assert.IsFalse(FLoaded[0]);
end;

procedure TAtlasPackageReloadServiceTests.NoAnswerSkipsTheSwap;
begin
  SetLength(FForms, 1);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FAnswer := False;
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, Integer(Length(FClosed)));
  Assert.IsTrue(Has(FMessages, 'A.dfm'));
end;

procedure TAtlasPackageReloadServiceTests.JobWithoutUserNeverAsks;
begin
  SetLength(FForms, 1);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', False);
  Assert.AreEqual(0, FAsked);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, Integer(Length(FClosed)));
end;

procedure TAtlasPackageReloadServiceTests.FormThatStaysOpenSkipsTheSwap;
begin
  SetLength(FForms, 1);
  FForms[0].Name := 'A.dfm';
  FForms[0].Classes := TArray<string>.Create('TToolGrid');
  FCloseWorks := False;
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, TAtlasIdePackageReload.Unloaded);
  Assert.IsTrue(Has(FMessages, 'A.dfm'));
end;

procedure TAtlasPackageReloadServiceTests.UnloadFailureIsReported;
begin
  FUnloadWorks := False;
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, TAtlasIdePackageReload.Unloaded);
  Assert.IsTrue(Has(FMessages, 'Tools.bpl'));
end;

procedure TAtlasPackageReloadServiceTests.AtlasItselfOnlyGetsOneNote;
begin
  TAtlasIdePackageReload.Before('D:\out\Atlas.IDE.Base.bpl', True);
  Assert.IsTrue(FLoaded[1]);
  TAtlasIdePackageReload.After('D:\out\Atlas.IDE.Base.bpl', False);
  Assert.AreEqual(0, Integer(Length(FMessages)));
  TAtlasIdePackageReload.After('D:\out\Atlas.IDE.Base.bpl', True);
  TAtlasIdePackageReload.After('D:\out\Atlas.IDE.Base.bpl', True);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.IsTrue(FLoaded[1]);
end;

procedure TAtlasPackageReloadServiceTests.UninstallReloadsWhatIsStillUnloaded;
begin
  TAtlasIdePackageReload.Before('D:\out\Tools.bpl', True);
  Assert.IsFalse(FLoaded[0]);
  TAtlasIdePackageReload.Uninstall;
  Assert.IsTrue(FLoaded[0]);
  Assert.AreEqual(0, TAtlasIdePackageReload.Unloaded);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageReloadServiceTests);

end.
