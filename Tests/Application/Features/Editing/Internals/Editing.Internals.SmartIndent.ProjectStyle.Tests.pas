unit Editing.Internals.SmartIndent.ProjectStyle.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Stil des Projekts hinter then, else und do (#3317).</summary>
  [TestFixture]
  TSmartIndentProjectStyleTests = class
  public
    [Test]
    procedure CountsProjectUnits;
    [Test]
    procedure IndentsWithoutExamples;
    [Test]
    procedure RemembersStylePerProject;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Editing.Internals.SmartIndent,
  Editing.Internals.SmartIndent.ProjectStyle;

const
  cAligned = 'begin'#10'  if A then'#10'  begin'#10'    B;'#10'  end;'#10'end.';
  cIndented = 'begin'#10'  if A then'#10'    B;'#10'end.';
  cNone = 'unit U;'#10'interface'#10'implementation'#10'end.';

type
  /// <summary>Dateien im Speicher; zählt die Lesezugriffe.</summary>
  TMemoryFiles = class
  private
    FTexts: TDictionary<string, string>;
    FReads: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function Reader: TDocumentReadText;
    property Texts: TDictionary<string, string> read FTexts;
    property Reads: Integer read FReads write FReads;
  end;

constructor TMemoryFiles.Create;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create(8);
end;

destructor TMemoryFiles.Destroy;
begin
  FTexts.Free;
  inherited;
end;

function TMemoryFiles.Reader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(FReads);
      Result := FTexts.TryGetValue(AFileName, AText);
    end;
end;

{ TSmartIndentProjectStyleTests }

procedure TSmartIndentProjectStyleTests.CountsProjectUnits;
var
  mFiles: TMemoryFiles;
begin
  mFiles := TMemoryFiles.Create;
  try
    mFiles.Texts.Add('a.pas', cAligned);
    mFiles.Texts.Add('b.pas', cAligned);
    mFiles.Texts.Add('c.dpr', cIndented);
    // Nur Units und Programme zählen.
    mFiles.Texts.Add('d.inc', cIndented + #10 + cIndented + #10 + cIndented);
    Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Keep, TSmartIndentProjectStyles.StyleOf(
      TArray<string>.Create('a.pas', 'b.pas', 'c.dpr', 'd.inc'), 2, mFiles.Reader()));
    Assert.AreEqual(3, mFiles.Reads);
    mFiles.Texts.Add('e.pas', cIndented);
    Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Indent, TSmartIndentProjectStyles.StyleOf(
      TArray<string>.Create('a.pas', 'b.pas', 'c.dpr', 'e.pas'), 2, mFiles.Reader()));
  finally
    mFiles.Free;
  end;
end;

procedure TSmartIndentProjectStyleTests.IndentsWithoutExamples;
var
  mFiles: TMemoryFiles;
begin
  mFiles := TMemoryFiles.Create;
  try
    mFiles.Texts.Add('a.pas', cNone);
    Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Indent, TSmartIndentProjectStyles.StyleOf(
      TArray<string>.Create('a.pas', 'fehlt.pas'), 2, mFiles.Reader()));
    Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Indent, TSmartIndentProjectStyles.StyleOf(nil, 2, mFiles.Reader()));
  finally
    mFiles.Free;
  end;
end;

procedure TSmartIndentProjectStyleTests.RemembersStylePerProject;
var
  mFiles: TMemoryFiles;
  mStyles: TSmartIndentProjectStyles;
  mList: TArray<string>;
begin
  mFiles := TMemoryFiles.Create;
  try
    mStyles := TSmartIndentProjectStyles.Create;
    try
      mFiles.Texts.Add('a.pas', cAligned);
      mFiles.Texts.Add('b.pas', cIndented);
      mFiles.Texts.Add('c.pas', cIndented);
      mList := TArray<string>.Create('a.pas');
      Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Keep, mStyles.StyleFor('P.dproj', mList, 2, mFiles.Reader()));
      Assert.AreEqual(1, mFiles.Reads);
      // Gemerkt, auch bei anderer Schreibweise des Projekts.
      Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Keep, mStyles.StyleFor('p.DPROJ', mList, 2, mFiles.Reader()));
      Assert.AreEqual(1, mFiles.Reads);
      // Andere Zahl der Projektdateien: neu gezählt.
      mList := TArray<string>.Create('a.pas', 'b.pas', 'c.pas');
      Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Indent, mStyles.StyleFor('P.dproj', mList, 2, mFiles.Reader()));
      Assert.AreEqual(4, mFiles.Reads);
      // Anderes Projekt: eigener Eintrag.
      Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Keep, mStyles.StyleFor('Q.dproj',
        TArray<string>.Create('a.pas'), 2, mFiles.Reader()));
      Assert.AreEqual(5, mFiles.Reads);
    finally
      mStyles.Free;
    end;
  finally
    mFiles.Free;
    mList := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSmartIndentProjectStyleTests);

end.
