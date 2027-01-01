/// <summary>Tests des Anbieters der Faltung großer Blöcke und der leeren Befehle (#2795).</summary>
unit Atlas.IDE.Editor.Folds.Providers.Blocks.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Ablauf des Hostings über den Vertrag: Antwort lesen, Block wählen, falten, wieder entfernen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasBlockFoldsProviderTests = class
  public
    /// <summary>Antwort lesen, Block wählen, Marken setzen, paaren und entfernen.</summary>
    [Test]
    procedure FoldsAndUnfolds;
    /// <summary>Die Anfrage nennt die Datei.</summary>
    [Test]
    procedure ParamsNameDocument;
    /// <summary>Befehle ohne laufendes Feature gelten als abgeschaltet.</summary>
    [Test]
    procedure EmptyActionsAreDisabled;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Folds.Contract,
  Atlas.IDE.Editor.Folds.Contract.Blocks,
  Atlas.IDE.Editor.Folds.Providers.Blocks;

const
  cText = 'begin'#13#10'  if X then begin'#13#10'    Y;'#13#10'  end;'#13#10'end;';
  cAnswer = '{"blocks":[{"kind":"if","open":{"line":1,"character":17},"close":{"line":3,"character":5},' +
    '"caption":"if X then"}]}';

/// <summary>AEdits von hinten in AText einsetzen, damit die Versätze davor gelten.</summary>
function Applied(const AText: string; const AEdits: TAtlasTextEdits): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := High(AEdits) downto 0 do
  begin
    Result := Copy(Result, 1, AEdits[mIndex].Start) + AEdits[mIndex].Insert +
      Copy(Result, AEdits[mIndex].Start + AEdits[mIndex].Count + 1, MaxInt);
  end;
end;

{ TAtlasBlockFoldsProviderTests }

procedure TAtlasBlockFoldsProviderTests.FoldsAndUnfolds;
var
  mFolds: IAtlasBlockFolds;
  mJson: TJSONValue;
  mBlocks: TArray<TAtlasBlockFold>;
  mMarkers: TArray<TAtlasBlockMarker>;
  mFolded: TArray<TAtlasFoldedBlock>;
  mText: string;
begin
  mFolds := TAtlasBlockFoldsProvider.Create;
  mJson := TJSONObject.ParseJSONValue(cAnswer);
  try
    mBlocks := mFolds.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual(0, mFolds.Innermost(mBlocks, 2, 3));
  Assert.AreEqual(-1, mFolds.Innermost(mBlocks, 2, 4), 'zu kurz');
  Assert.AreEqual(1, Integer(Length(mFolds.Large(mBlocks, 3))));
  mText := Applied(cText, mFolds.FoldEdits(cText, mBlocks));
  mMarkers := mFolds.Markers(mText);
  mFolded := mFolds.Folded(mMarkers);
  Assert.AreEqual(1, Integer(Length(mFolded)));
  Assert.IsTrue(mFolded[0].Contains(1) and mFolded[0].Contains(3), 'Kopf- und Schlusszeile gehören dazu');
  Assert.IsFalse(mFolded[0].Contains(4));
  Assert.AreEqual(cText, Applied(mText, mFolds.RemoveEdits(mMarkers)));
end;

procedure TAtlasBlockFoldsProviderTests.ParamsNameDocument;
var
  mFolds: IAtlasBlockFolds;
begin
  mFolds := TAtlasBlockFoldsProvider.Create;
  Assert.AreEqual('{"textDocument":{"uri":"file:///C:/A.pas"}}', mFolds.Params('file:///C:/A.pas'));
end;

procedure TAtlasBlockFoldsProviderTests.EmptyActionsAreDisabled;
begin
  Assert.IsFalse(Default(TAtlasBlockFoldActions).IsEnabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBlockFoldsProviderTests);

end.
