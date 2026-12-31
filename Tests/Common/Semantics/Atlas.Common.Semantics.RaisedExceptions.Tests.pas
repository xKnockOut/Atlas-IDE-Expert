unit Atlas.Common.Semantics.RaisedExceptions.Tests;

// Ergebnis von „Kann auslösen“ (#2598): Weg vom Ziel zur auslösenden Stelle und Vollständigkeit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Semantics.RaisedExceptions;

type
  [TestFixture]
  TRaisedExceptionsTests = class
  private
    function Sample: TRaisedExceptions;
  public
    [Test]
    procedure PathRunsFromRaiserToTarget;
    [Test]
    procedure LimitsAreNotEmpty;
  end;

implementation

function Item(const AClassName: string; AOrigin: TRaiseOrigin; const APath: TArray<string>;
  const AFileName: string; ALine: Integer): TRaisedException;
begin
  Result := Default(TRaisedException);
  Result.ClassName := AClassName;
  Result.Origin := AOrigin;
  Result.Path := APath;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function TRaisedExceptionsTests.Sample: TRaisedExceptions;
begin
  Result := Default(TRaisedExceptions);
  Result.Target := 'Load';
  Result.Depth := 3;
  Result.Items := [Item('EFOpenError', TRaiseOrigin.Library_, TArray<string>.Create('ReadText',
    'TFileStream.Create'), 'C:\P\Config.pas', 20), Item('EAtlasConfig', TRaiseOrigin.Statement, nil,
    'C:\P\Parser.pas', 411)];
  Result.Virtuals := 2;
end;

procedure TRaisedExceptionsTests.PathRunsFromRaiserToTarget;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := Sample;
  Assert.AreEqual('TFileStream.Create ← ReadText ← Load', mRaises.PathText(mRaises.Items[0]));
  Assert.AreEqual('', mRaises.PathText(mRaises.Items[1]));
end;

procedure TRaisedExceptionsTests.LimitsAreNotEmpty;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := Default(TRaisedExceptions);
  Assert.IsTrue(mRaises.IsEmpty);
  mRaises.Truncated := True;
  Assert.IsFalse(mRaises.IsEmpty);
end;

end.
