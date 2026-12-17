unit Mcp.Tools.Change.Tests;

// get_affected_tests (#1353) mit units (#4053): Das Werkzeug reicht Units, Tiefe und Format an den Host weiter;
// units und base zusammen sind ein Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpToolsChangeTests = class
  public
    [Test]
    procedure UnitsReachTheHost;
    [Test]
    procedure UnitsAndBaseExcludeEachOther;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Mcp.Server,
  Mcp.Contract.AffectedTests,
  Mcp.Tools.Context,
  Mcp.Tools.Change;

type
  /// <summary>Merkt sich die letzte Anfrage.</summary>
  TFakeAffectedTests = class(TInterfacedObject, IMcpAffectedTests)
  private
    FLast: ^TMcpAffectedQuery;
  public
    constructor Create(ALast: Pointer);
    function Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
  end;

constructor TFakeAffectedTests.Create(ALast: Pointer);
begin
  inherited Create;
  FLast := ALast;
end;

function TFakeAffectedTests.Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
begin
  FLast^ := AQuery;
  AText := 'Bericht';
  AError := '';
  Result := True;
end;

/// <summary>Antwort von get_affected_tests mit den Argumenten AArguments (JSON) als Text.</summary>
function Call(const AArguments: string; out AQuery: TMcpAffectedQuery): string;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mParams, mCalled: TJSONObject;
begin
  AQuery := Default(TMcpAffectedQuery);
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Root := 'C:\Projekt';
    mContext.Adapters.AffectedTests := TFakeAffectedTests.Create(@AQuery);
    RegisterAffectedTestsTool(mContext);
    mParams := TJSONObject.Create;
    try
      mParams.AddPair('name', 'get_affected_tests');
      mParams.AddPair('arguments', TJsonRead.ParseObject(AArguments));
      mCalled := mServer.CallTool(mParams);
      try
        Result := mCalled.ToJSON;
      finally
        mCalled.Free;
      end;
    finally
      mParams.Free;
    end;
  finally
    mServer.Free;
  end;
end;

{ TMcpToolsChangeTests }

procedure TMcpToolsChangeTests.UnitsReachTheHost;
var
  mQuery: TMcpAffectedQuery;
begin
  Assert.Contains(Call('{"units":["Kasse","Lager/Lager.pas"],"depth":2,"format":"fpclist"}', mQuery), 'Bericht');
  Assert.AreEqual('Kasse,Lager/Lager.pas', string.Join(',', mQuery.Units));
  Assert.AreEqual(2, mQuery.Depth);
  Assert.AreEqual('fpclist', mQuery.Format);
  Assert.AreEqual('C:\Projekt', mQuery.Root);
end;

procedure TMcpToolsChangeTests.UnitsAndBaseExcludeEachOther;
var
  mQuery: TMcpAffectedQuery;
  mText: string;
begin
  mText := Call('{"units":["Kasse"],"base":"main"}', mQuery);
  Assert.Contains(mText, '"isError":true');
  Assert.Contains(mText, 'units');
  Assert.AreEqual(0, Integer(Length(mQuery.Units)), 'nicht beim Host angekommen');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsChangeTests);

end.
