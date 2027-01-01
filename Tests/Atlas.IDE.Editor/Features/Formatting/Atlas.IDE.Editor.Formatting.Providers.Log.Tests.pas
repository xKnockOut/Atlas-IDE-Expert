/// <summary>Tests des Anbieters der Protokollzeilen beim Formatieren (#43).</summary>
unit Atlas.IDE.Editor.Formatting.Providers.Log.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Beide Zeilen über den Vertrag.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasFormatLogProviderTests = class
  public
    /// <summary>Anfrage und Antwort nennen Bereich und Zahl der Änderungen.</summary>
    [Test]
    procedure RequestAndAnswer;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Formatting.Contract,
  Atlas.IDE.Editor.Formatting.Providers.Log;

{ TAtlasFormatLogProviderTests }

procedure TAtlasFormatLogProviderTests.RequestAndAnswer;
var
  mLog: IAtlasFormatLog;
begin
  mLog := TAtlasFormatLogProvider.New;
  Assert.AreEqual('Format: block valid=yes size=9, selection lines 2-4 -> rangeFormatting',
    mLog.Request(True, 9, TLspRange.Create(1, 0, 3, 5)));
  Assert.AreEqual('Format: 0 edits', mLog.Answer(nil, TLspRange.Create(1, 0, 3, 5)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormatLogProviderTests);

end.
