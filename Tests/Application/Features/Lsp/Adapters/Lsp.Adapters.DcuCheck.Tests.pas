unit Lsp.Adapters.DcuCheck.Tests;

// Befehl atlas.server.dcuCheck (#552): Befunde als JSON, Dateien mit Rolle und Abholbarkeit, Fehler ohne Argumente.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspDcuCheckTests = class
  public
    [Test]
    procedure DuplicateIsAnsweredWithFilesRolesAndRemovable;
    [Test]
    procedure StaleNamesTheSourceAndItsDate;
    [Test]
    procedure ForeignNamesBothHeaders;
    [Test]
    procedure InstallFileIsNeverRemovable;
    [Test]
    procedure UnitsRestrictTheAnswer;
    [Test]
    procedure CleanProjectHasNoFinding;
    [Test]
    procedure NoArgumentsIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.DcuCheck,
  Lsp.Adapters.DcuCheck;

const
  cLibA = 'C:\Libs\A';
  cLibB = 'C:\Libs\B';
  cRtl = 'C:\Delphi\37.0\lib\win32\release';
  cOld = 44000.5;
  cNew = 45000.5;

function Listing(const AName: string; AStamp: TDateTime): TDcuListing;
begin
  Result.Name := AName;
  Result.Stamp := AStamp;
end;

function ListFor(const AFolder: string): TArray<TDcuListing>;
begin
  Result := nil;
  if SameText(AFolder, cLibA) then
  begin
    Result := [Listing('Foo.dcu', cOld), Listing('Foo.pas', cNew), Listing('Bar.dcu', cOld)];
  end
  else if SameText(AFolder, cLibB) then
  begin
    Result := [Listing('Foo.dcu', cNew), Listing('Bar.dcu', cNew)];
  end
  else if SameText(AFolder, cRtl) then
  begin
    Result := [Listing('A.dcu', cOld), Listing('B.dcu', cOld), Listing('C.dcu', cOld)];
  end;
end;

function Bytes(AValue: Byte): TBytes;
var
  mIndex: Integer;
begin
  SetLength(Result, 4);
  for mIndex := 0 to 3 do
  begin
    Result[mIndex] := AValue + mIndex;
  end;
end;

function HeaderFor(const AFileName: string; ACount: Integer): TBytes;
begin
  Result := Bytes(1);
  if AFileName.EndsWith('Foo.dcu') and AFileName.StartsWith(cLibB) then
  begin
    Result := Bytes(9);
  end;
end;

function Escaped(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '\\', [rfReplaceAll]);
end;

function Arguments(const AUnits: string): TJSONArray;
var
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.ParseJSONValue('{"outputFolder":"","searchPaths":["' + Escaped(cLibA) + '","' +
    Escaped(cLibB) + '"],"libraryPaths":["' + Escaped(cRtl) + '"],"installFolder":"C:\\Delphi\\37.0","units":[' +
    AUnits + ']}') as TJSONObject;
  Result := TJSONArray.Create;
  Result.AddElement(mOptions);
end;

function FindingsOf(AAnswer: TJSONObject; const AKind: string): TArray<TJSONObject>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  for mItem in (AAnswer.GetValue('findings') as TJSONArray) do
  begin
    if (mItem as TJSONObject).GetValue<string>('kind') = AKind then
    begin
      Result := Result + [mItem as TJSONObject];
    end;
  end;
end;

procedure TLspDcuCheckTests.DuplicateIsAnsweredWithFilesRolesAndRemovable;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mFound: TArray<TJSONObject>;
  mFiles: TJSONArray;
begin
  mArgs := Arguments('"Bar"');
  try
    mAnswer := TLspDcuCheck.Run(mArgs, ListFor, HeaderFor);
    try
      mFound := FindingsOf(mAnswer, 'duplicate');
      Assert.AreEqual(1, Integer(Length(mFound)));
      Assert.AreEqual('Bar', mFound[0].GetValue<string>('unit'));
      mFiles := mFound[0].GetValue('files') as TJSONArray;
      Assert.AreEqual(2, Integer(mFiles.Count));
      Assert.AreEqual('search', (mFiles.Items[0] as TJSONObject).GetValue<string>('role'));
      Assert.AreEqual('Bar.dcu', (mFiles.Items[0] as TJSONObject).GetValue<string>('name'));
      Assert.IsTrue((mFiles.Items[0] as TJSONObject).GetValue<Boolean>('removable'), 'ältere Kopie');
      Assert.IsFalse((mFiles.Items[1] as TJSONObject).GetValue<Boolean>('removable'), 'neueste bleibt');
      Assert.AreEqual(19, Integer(Length((mFiles.Items[0] as TJSONObject).GetValue<string>('date'))),
        'Datum mit Uhrzeit');
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspDcuCheckTests.StaleNamesTheSourceAndItsDate;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mFound: TArray<TJSONObject>;
begin
  mArgs := Arguments('"Foo"');
  try
    mAnswer := TLspDcuCheck.Run(mArgs, ListFor, HeaderFor);
    try
      mFound := FindingsOf(mAnswer, 'stale');
      Assert.AreEqual(1, Integer(Length(mFound)));
      Assert.IsTrue(mFound[0].GetValue<string>('source').EndsWith('Foo.pas'));
      Assert.AreNotEqual('', mFound[0].GetValue<string>('sourceDate'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspDcuCheckTests.ForeignNamesBothHeaders;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mFound: TArray<TJSONObject>;
begin
  mArgs := Arguments('"Foo"');
  try
    mAnswer := TLspDcuCheck.Run(mArgs, ListFor, HeaderFor);
    try
      Assert.IsTrue(mAnswer.GetValue<Boolean>('foreignChecked'));
      mFound := FindingsOf(mAnswer, 'foreign');
      Assert.AreEqual(1, Integer(Length(mFound)));
      Assert.AreEqual('090A0B0C', mFound[0].GetValue<string>('header'));
      Assert.AreEqual('01020304', mFound[0].GetValue<string>('reference'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspDcuCheckTests.InstallFileIsNeverRemovable;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mItem, mFile: TJSONValue;
begin
  mArgs := Arguments('');
  try
    mAnswer := TLspDcuCheck.Run(mArgs, ListFor, HeaderFor);
    try
      for mItem in (mAnswer.GetValue('findings') as TJSONArray) do
      begin
        for mFile in ((mItem as TJSONObject).GetValue('files') as TJSONArray) do
        begin
          if (mFile as TJSONObject).GetValue<string>('role') = 'install' then
          begin
            Assert.IsFalse((mFile as TJSONObject).GetValue<Boolean>('removable'));
          end;
        end;
      end;
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspDcuCheckTests.UnitsRestrictTheAnswer;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mItem: TJSONValue;
begin
  mArgs := Arguments('"Bar"');
  try
    mAnswer := TLspDcuCheck.Run(mArgs, ListFor, HeaderFor);
    try
      for mItem in (mAnswer.GetValue('findings') as TJSONArray) do
      begin
        Assert.AreEqual('Bar', (mItem as TJSONObject).GetValue<string>('unit'));
      end;
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspDcuCheckTests.CleanProjectHasNoFinding;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArgs := TJSONArray.Create;
  try
    mArgs.AddElement(TJSONObject.Create);
    mAnswer := TLspDcuCheck.Run(mArgs,
      function(const AFolder: string): TArray<TDcuListing>
      begin
        Result := nil;
      end, HeaderFor);
    try
      Assert.AreEqual(0, Integer(Length(TJsonRead.Strings(mAnswer, 'nothing'))));
      Assert.AreEqual(0, Integer(Length(TJsonRead.Objects(mAnswer, 'findings'))));
      Assert.AreEqual(0, mAnswer.GetValue<Integer>('folders'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspDcuCheckTests.NoArgumentsIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      TLspDcuCheck.Run(nil, ListFor, HeaderFor).Free;
    end, EJsonRpcError);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspDcuCheckTests);

end.
