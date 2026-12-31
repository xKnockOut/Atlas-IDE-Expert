unit Atlas.Plugin.Projects.ContextJson.Tests;

// Projektkontext als JSON für den Server (#396).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProjectContextJsonTests = class
  public
    [Test]
    procedure WritesJson;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.ContextJson;

function Sample: TAtlasProjectContext;
begin
  Result := Default(TAtlasProjectContext);
  Result.Project := 'C:\P\A.dproj';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.BdsVersion := '23.0';
  Result.Defines := ['DEBUG'];
  Result.SearchPaths := ['..\Lib'];
  Result.Namespaces := ['System', 'Vcl'];
end;

{ TAtlasProjectContextJsonTests }

procedure TAtlasProjectContextJsonTests.WritesJson;
var
  mJson: TJSONObject;
  mContext: TAtlasProjectContext;
begin
  mJson := TAtlasProjectContextJson.ToJson(Sample);
  try
    Assert.AreEqual('C:\P\A.dproj', mJson.GetValue<string>('project'));
    Assert.AreEqual('Win32', mJson.GetValue<string>('platform'));
    Assert.AreEqual('23.0', mJson.GetValue<string>('bdsVersion'));
    Assert.AreEqual('["DEBUG"]', mJson.GetValue<TJSONArray>('defines').ToJSON);
    Assert.AreEqual('["System","Vcl"]', mJson.GetValue<TJSONArray>('namespaces').ToJSON);
    // Ohne Bibliothekspfade nimmt der Server die der Installation.
    Assert.IsNull(mJson.FindValue('libraryPaths'));
    Assert.IsNull(mJson.FindValue('naming'));
    Assert.AreEqual('false', mJson.GetValue('active').ToJSON);
  finally
    mJson.Free;
  end;
  // Präfix-Vorgaben der Projektdatei (#452): nur die gesetzten, auch leer.
  mContext := Sample;
  mContext.HasNaming[TAtlasProjectNamingKind.Field] := True;
  mContext.Naming[TAtlasProjectNamingKind.Field] := 'F';
  mContext.HasNaming[TAtlasProjectNamingKind.Local] := True;
  // Konstanten für naming-prefix (#1111).
  mContext.HasNaming[TAtlasProjectNamingKind.Constant] := True;
  mContext.Naming[TAtlasProjectNamingKind.Constant] := 'c';
  mJson := TAtlasProjectContextJson.ToJson(mContext);
  try
    Assert.AreEqual('{"field":"F","local":"","constant":"c"}', mJson.GetValue<TJSONObject>('naming').ToJSON);
  finally
    mJson.Free;
  end;
  mContext := Sample;
  mContext.Active := True;
  mJson := TAtlasProjectContextJson.ToJson(mContext);
  try
    Assert.AreEqual('true', mJson.GetValue('active').ToJSON);
    Assert.IsNull(mJson.FindValue('formatFunctions'));
  finally
    mJson.Free;
  end;
  // Formatroutinen der Projektdatei (#451).
  mContext := Sample;
  SetLength(mContext.FormatFunctions, 1);
  mContext.FormatFunctions[0].Name := 'Log';
  mContext.FormatFunctions[0].FormatIndex := 1;
  mJson := TAtlasProjectContextJson.ToJson(mContext);
  try
    Assert.AreEqual('[{"name":"Log","formatIndex":1}]', mJson.GetValue<TJSONArray>('formatFunctions').ToJSON);
  finally
    mJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectContextJsonTests);

end.
