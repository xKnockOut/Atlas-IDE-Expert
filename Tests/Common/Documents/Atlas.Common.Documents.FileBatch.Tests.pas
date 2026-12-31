unit Atlas.Common.Documents.FileBatch.Tests;

// Tests für TFileBatch: alle Dateien oder keine.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFileBatchTests = class
  public
    [Test]
    procedure WritesAllFiles;
    [Test]
    procedure RollsBackOnError;
    /// <summary>Der Schreibfehler bleibt in der Meldung und (Delphi) als InnerException erhalten (#3919).</summary>
    [Test]
    procedure KeepsWriteErrorAsInner;
    [Test]
    procedure NamesFilesThatWereNotRestored;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.FileBatch;

{ TFileBatchTests }

procedure TFileBatchTests.WritesAllFiles;
var
  mNames: string;
begin
  mNames := '';
  Assert.AreEqual(2, TFileBatch.WriteAll(TArray<string>.Create('A.pas', 'B.pas'),
    TArray<string>.Create('alt A', 'alt B'), TArray<string>.Create('neu A', 'neu B'),
    procedure(const AFileName, AText: string)
    begin
      mNames := mNames + AFileName + '=' + AText + ';';
    end));
  Assert.AreEqual('A.pas=neu A;B.pas=neu B;', mNames);
end;

procedure TFileBatchTests.RollsBackOnError;
var
  mLog: TList<string>;
begin
  mLog := TList<string>.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        TFileBatch.WriteAll(TArray<string>.Create('A.pas', 'B.pas'), TArray<string>.Create('alt A', 'alt B'),
          TArray<string>.Create('neu A', 'neu B'),
          procedure(const AFileName, AText: string)
          begin
            if AFileName = 'B.pas' then
            begin
              raise EInOutError.Create('gesperrt');
            end;
            mLog.Add(AFileName + '=' + AText);
          end);
      end, EFileBatchWrite);
    Assert.AreEqual('A.pas=neu A|A.pas=alt A', string.Join('|', mLog.ToArray));
  finally
    mLog.Free;
  end;
end;

procedure TFileBatchTests.KeepsWriteErrorAsInner;
begin
  try
    TFileBatch.WriteAll(TArray<string>.Create('A.pas'), TArray<string>.Create('alt A'), TArray<string>.Create('neu A'),
      procedure(const AFileName, AText: string)
      begin
        raise EInOutError.Create('gesperrt');
      end);
    Assert.Fail('EFileBatchWrite erwartet');
  except
    on E: EFileBatchWrite do
    begin
      Assert.Contains(E.Message, 'gesperrt');
      // FPC kennt keine InnerException; DelphiCompat wirft dort nur die äußere Ausnahme.
      {$IFNDEF FPC}
      Assert.IsTrue(E.InnerException is EInOutError);
      {$ENDIF}
    end;
  end;
end;

procedure TFileBatchTests.NamesFilesThatWereNotRestored;
var
  mMessage: string;
begin
  mMessage := '';
  try
    TFileBatch.WriteAll(TArray<string>.Create('A.pas', 'B.pas', 'C.pas'),
      TArray<string>.Create('alt A', 'alt B', 'alt C'), TArray<string>.Create('neu A', 'neu B', 'neu C'),
      procedure(const AFileName, AText: string)
      begin
        if (AFileName = 'C.pas') or (AText = 'alt A') then
        begin
          raise EInOutError.Create('gesperrt');
        end;
      end);
  except
    on E: EFileBatchWrite do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.IsTrue(mMessage.Contains('A.pas'), mMessage);
  Assert.IsFalse(mMessage.Contains('B.pas'), mMessage);
  Assert.IsFalse(mMessage.Contains('alle Dateien'), mMessage);
end;

initialization
  TDUnitX.RegisterTestFixture(TFileBatchTests);

end.
