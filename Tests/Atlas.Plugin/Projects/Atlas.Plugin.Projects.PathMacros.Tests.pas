unit Atlas.Plugin.Projects.PathMacros.Tests;

// Tests für Makros und Pfade eines Projekts (#759): verbinden, einsetzen (IDE vor Umgebung, verschachtelt) und
// übersprungene Pfade.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPathMacrosTests = class
  public
    [Test]
    procedure CombinesPaths;
    [Test]
    procedure ExpandsVariables;
    [Test]
    procedure ExpandsNestedMacrosAndNamesUnknown;
    [Test]
    procedure MacrosPreferIdeOverEnvironment;
    [Test]
    procedure CollectsSkippedMacros;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.PathMacros;

{ TAtlasPathMacrosTests }

procedure TAtlasPathMacrosTests.CombinesPaths;
begin
  Assert.AreEqual('C:\P\Lib\X', TAtlasPathExpansion.Combine('C:\P\Src', '..\Lib\.\X'));
  Assert.AreEqual('C:\P\Src', TAtlasPathExpansion.Combine('C:\P\Src\', ''));
  Assert.AreEqual('D:\Abs\Y.pas', TAtlasPathExpansion.Combine('C:\P', 'D:/Abs/Y.pas'));
  Assert.AreEqual('\\srv\share\a', TAtlasPathExpansion.Combine('\\srv\share', 'a'));
  Assert.AreEqual('C:\', TAtlasPathExpansion.Combine('C:\P', '..\..\..'));
end;

procedure TAtlasPathMacrosTests.ExpandsVariables;
var
  mVariable: TAtlasPathVariable;
begin
  mVariable :=
    function(const AName: string): string
    begin
      Result := '';
      if SameText(AName, 'BDS') then
      begin
        Result := 'C:\Delphi';
      end
      else if SameText(AName, 'Platform') then
      begin
        Result := 'Win64';
      end;
    end;
  Assert.AreEqual('C:\Delphi\lib\Win64\release', TAtlasPathExpansion.ExpandPath('$(BDS)\lib\$(Platform)\release\',
    'C:\P', mVariable));
  Assert.AreEqual('C:\Lib', TAtlasPathExpansion.ExpandPath(' ..\Lib ', 'C:\P', mVariable));
  Assert.AreEqual('', TAtlasPathExpansion.ExpandPath('$(Unknown)\x', 'C:\P', mVariable));
  Assert.AreEqual('', TAtlasPathExpansion.ExpandPath('$(BDS', 'C:\P', mVariable));
  Assert.AreEqual('', TAtlasPathExpansion.ExpandPath('  ', 'C:\P', mVariable));
  Assert.AreEqual('C:\P\x', TAtlasPathExpansion.ExpandPath('x', 'C:\P', nil));
end;

procedure TAtlasPathMacrosTests.ExpandsNestedMacrosAndNamesUnknown;
var
  mVariable: TAtlasPathVariable;
  mUnknown: string;
begin
  mVariable :=
    function(const AName: string): string
    begin
      Result := '';
      if SameText(AName, 'BDS') then
      begin
        Result := 'C:\Delphi';
      end
      else if SameText(AName, 'BDSLIB') then
      begin
        Result := '$(BDS)\lib';
      end
      else if SameText(AName, 'Loop') then
      begin
        Result := '$(Loop)';
      end;
    end;
  Assert.AreEqual('C:\Delphi\lib\x', TAtlasPathExpansion.ExpandPath('$(BDSLIB)\x', 'C:\P', mVariable, mUnknown));
  Assert.AreEqual('', mUnknown);
  Assert.AreEqual('', TAtlasPathExpansion.ExpandPath('$(BDS)\$( MyLib )\src', 'C:\P', mVariable, mUnknown));
  Assert.AreEqual('MyLib', mUnknown);
  // Ein Wert, der sich selbst enthält, endet nach MaxExpansions als unbekannt.
  Assert.AreEqual('', TAtlasPathExpansion.ExpandPath('$(Loop)', 'C:\P', mVariable, mUnknown));
  Assert.AreEqual('Loop', mUnknown);
  Assert.AreEqual('', TAtlasPathExpansion.ExpandPath('$(Open', 'C:\P', mVariable, mUnknown));
  Assert.AreEqual('Open', mUnknown);
end;

procedure TAtlasPathMacrosTests.MacrosPreferIdeOverEnvironment;
var
  mMacros: TAtlasPathMacros;
  mVariable: TAtlasPathVariable;
begin
  mMacros := TAtlasPathMacros.Create(
    function(const AName: string): string
    begin
      Result := '';
      if SameText(AName, 'BDSLIB') then
      begin
        Result := 'E:\Env\lib';
      end
      else if SameText(AName, 'MYLIB') then
      begin
        Result := 'E:\MyLib';
      end
      else if SameText(AName, 'BDSCOMMONDIR') then
      begin
        Result := 'E:\Public';
      end;
    end);
  // Umgebungsvariable aus den IDE-Optionen überschreibt die des Prozesses.
  mMacros.Add('MyLib', 'D:\Override');
  mMacros.Add('Empty', '');
  mMacros.AddBds('C:\Delphi\');
  mMacros.AddProject('C:\Work\App\App.dproj', 'Win64', 'Debug');
  Assert.AreEqual('D:\Override', mMacros.Value('MYLIB'));
  Assert.AreEqual('C:\Delphi', mMacros.Value('bds'));
  // BDS-Werte der IDE gehen der Umgebung vor.
  Assert.AreEqual('C:\Delphi\lib', mMacros.Value('BDSLIB'));
  Assert.AreEqual('C:\Delphi\bin', mMacros.Value('BDSBIN'));
  Assert.AreEqual('E:\Public', mMacros.Value('BDSCOMMONDIR'));
  Assert.AreEqual('', mMacros.Value('Empty'));
  Assert.AreEqual('Win64', mMacros.Value('Platform'));
  Assert.AreEqual('Debug', mMacros.Value('Config'));
  Assert.AreEqual('C:\Work\App', mMacros.Value('ProjectDir'));
  Assert.AreEqual('App', mMacros.Value('ProjectName'));
  Assert.AreEqual('App.dproj', mMacros.Value('ProjectFilename'));
  Assert.AreEqual('C:\Work\App\', mMacros.Value('MSBuildThisFileDirectory'));
  Assert.AreEqual('Work\App', mMacros.Value('MSBuildProjectDirectoryNoRoot'));
  // Ausgabedatei des Projekts (#4002); OUTPUTDIR endet wie in MSBuild mit dem Trenner.
  mMacros.AddOutput('C:\Work\Bin\App.exe');
  Assert.AreEqual('C:\Work\Bin\', mMacros.Value('OutputDir'));
  Assert.AreEqual('C:\Work\Bin\App.exe', mMacros.Value('OUTPUTPATH'));
  Assert.AreEqual('App.exe', mMacros.Value('OUTPUTFILENAME'));
  Assert.AreEqual('App', mMacros.Value('OUTPUTNAME'));
  Assert.AreEqual('.exe', mMacros.Value('OUTPUTEXT'));
  mMacros.AddOutput('');
  Assert.AreEqual('App', mMacros.Value('OUTPUTNAME'), 'ohne Ausgabedatei ändert sich nichts');
  // AddDefault ändert nichts Gesetztes.
  mMacros.AddDefault('Platform', 'Win32');
  Assert.AreEqual('Win64', mMacros.Value('Platform'));
  mVariable := mMacros.Variable();
  Assert.AreEqual('C:\Delphi\lib\Win64\release', TAtlasPathExpansion.ExpandPath('$(BDSLIB)\$(Platform)\release',
    'C:\P', mVariable));
  Assert.AreEqual('C:\Work\App\Lib', TAtlasPathExpansion.ExpandPath('$(ProjectDir)\Lib', 'C:\P', mVariable));
  Assert.AreEqual('C:\Work\App\Lib', TAtlasPathExpansion.ExpandPath('$(MSBuildThisFileDirectory)Lib', 'C:\P',
    mVariable));
end;

procedure TAtlasPathMacrosTests.CollectsSkippedMacros;
var
  mSkipped: TArray<string>;
  mPaths: TArray<string>;
  mVariable: TAtlasPathVariable;
begin
  mVariable :=
    function(const AName: string): string
    begin
      Result := '';
      if SameText(AName, 'BDS') then
      begin
        Result := 'C:\Delphi';
      end;
    end;
  mSkipped := ['OLD'];
  mPaths := TAtlasPathExpansion.ExpandPaths(['$(BDS)\lib', '$(MyLib)\src', '$(MYLIB)\inc', '$(Other)', '', 'Rel',
    '$(old)'], 'C:\P', mVariable, mSkipped);
  Assert.AreEqual('C:\Delphi\lib|C:\P\Rel', string.Join('|', mPaths));
  Assert.AreEqual('OLD|MyLib|Other', string.Join('|', mSkipped));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPathMacrosTests);

end.
