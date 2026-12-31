unit Atlas.IDE.Base.Framework.Setup.Extensions.Tests;

// Tests für die Erkennung überlappender Erweiterungen (#3380).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasExtensionOverlapsTests = class
  public
    [Test]
    procedure CnPackOverlapsOnlyWhatAtlasDraws;
    [Test]
    procedure MmxOverlapsBlockLines;
    [Test]
    procedure CompletionExtensionsOverlapCompletion;
    [Test]
    procedure NothingWithoutKnownExtensionOrOwnDisplay;
  end;

implementation

uses
  Atlas.IDE.Base.Framework.Setup.Extensions;

/// <summary>Überschneidungen als Text, z. B. "0,1" (Ordinalwerte).</summary>
function Describe(const AOverlaps: TArray<TAtlasExtensionOverlap>): string;
var
  mOverlap: TAtlasExtensionOverlap;
begin
  Result := '';
  for mOverlap in AOverlaps do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + Chr(Ord('0') + Ord(mOverlap));
  end;
end;

function Modules(const AName: string): TArray<string>;
begin
  SetLength(Result, 3);
  Result[0] := 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\coreide370.bpl';
  Result[1] := AName;
  Result[2] := 'C:\Atlas\Atlas.IDE.Base370.bpl';
end;

procedure TAtlasExtensionOverlapsTests.CnPackOverlapsOnlyWhatAtlasDraws;
var
  mFound: TArray<TAtlasExtensionOverlap>;
begin
  mFound := TAtlasExtensionOverlaps.Find(Modules('C:\CnPack\CnWizards_D120.dll'),
    [TAtlasOwnDisplay.Guides, TAtlasOwnDisplay.Brackets, TAtlasOwnDisplay.Completion]);
  Assert.AreEqual('0,1,2', Describe(mFound));
  // Atlas-Blocklinien aus: nur Klammern und Vervollständigung überschneiden sich.
  mFound := TAtlasExtensionOverlaps.Find(Modules('C:\CnPack\cnwizards_d130.dll'),
    [TAtlasOwnDisplay.Brackets, TAtlasOwnDisplay.Completion]);
  Assert.AreEqual(Integer(2), Integer(Length(mFound)));
  Assert.AreEqual(Ord(TAtlasExtensionOverlap.CnPackBrackets), Ord(mFound[0]));
  Assert.AreEqual(Ord(TAtlasExtensionOverlap.CnPackCompletion), Ord(mFound[1]));
end;

procedure TAtlasExtensionOverlapsTests.MmxOverlapsBlockLines;
var
  mFound: TArray<TAtlasExtensionOverlap>;
begin
  // Pfad mit / wird wie mit \ getrennt.
  mFound := TAtlasExtensionOverlaps.Find(Modules('C:/ModelMakerTools/MMX/MMX_Delphi13.dll'),
    [TAtlasOwnDisplay.Guides, TAtlasOwnDisplay.Completion]);
  Assert.AreEqual(Integer(1), Integer(Length(mFound)));
  Assert.AreEqual(Ord(TAtlasExtensionOverlap.MmxStructure), Ord(mFound[0]));
end;

procedure TAtlasExtensionOverlapsTests.CompletionExtensionsOverlapCompletion;
var
  mFound: TArray<TAtlasExtensionOverlap>;
begin
  mFound := TAtlasExtensionOverlaps.Find(TArray<string>.Create('D:\Bpl\Castalia290.bpl', 'D:\Bpl\CodeInsightPlus.bpl'),
    [TAtlasOwnDisplay.Completion]);
  Assert.AreEqual(Integer(2), Integer(Length(mFound)));
  Assert.AreEqual(Ord(TAtlasExtensionOverlap.CastaliaCompletion), Ord(mFound[0]));
  Assert.AreEqual(Ord(TAtlasExtensionOverlap.CodeInsightPlusCompletion), Ord(mFound[1]));
end;

procedure TAtlasExtensionOverlapsTests.NothingWithoutKnownExtensionOrOwnDisplay;
begin
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasExtensionOverlaps.Find(Modules('C:\Bpl\GExperts1.3.bpl'),
    [TAtlasOwnDisplay.Guides, TAtlasOwnDisplay.Brackets, TAtlasOwnDisplay.Completion]))));
  // CnPack geladen, aber Atlas zeichnet nichts davon selbst.
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasExtensionOverlaps.Find(Modules('C:\CnPack\CnWizards_D120.dll'),
    []))));
  // Ein Ordner namens MMX macht kein Modul zu MMX.
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasExtensionOverlaps.Find(Modules('C:\MMX\Other.dll'),
    [TAtlasOwnDisplay.Guides]))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExtensionOverlapsTests);

end.
