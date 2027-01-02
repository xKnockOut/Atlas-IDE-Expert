/// <summary>Tests zu den Texten der Fehler der KI-Anbieter.</summary>
unit Atlas.IDE.Assistants.Ai.Internals.Errors.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasAiErrorTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAiErrorTextsTests = class
  public
    /// <summary>Jeder Fehler hat einen eigenen Text, ohne Fehler steht nichts da.</summary>
    [Test]
    procedure EveryErrorHasItsOwnText;
    /// <summary>Die Texte sagen, was zu tun ist: Schlüssel, Modell, Zeitgrenze, Erreichbarkeit.</summary>
    [Test]
    procedure TextsNameTheCause;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Internals.Errors;

{ TAtlasAiErrorTextsTests }

procedure TAtlasAiErrorTextsTests.EveryErrorHasItsOwnText;
var
  mError: TAtlasAiError;
  mOther: TAtlasAiError;
begin
  for mError := Low(TAtlasAiError) to High(TAtlasAiError) do
  begin
    Assert.AreEqual(mError = TAtlasAiError.None, TAtlasAiErrorTexts.Text(mError) = '');
    for mOther := Low(TAtlasAiError) to High(TAtlasAiError) do
    begin
      Assert.AreEqual(mError = mOther, TAtlasAiErrorTexts.Text(mError) = TAtlasAiErrorTexts.Text(mOther),
        TAtlasAiErrorTexts.Text(mError));
    end;
  end;
end;

procedure TAtlasAiErrorTextsTests.TextsNameTheCause;
var
  mSaved: TAtlasLanguage;

  procedure Check(AError: TAtlasAiError; const AText: string);
  begin
    Assert.AreEqual(AText, TAtlasAiErrorTexts.Text(AError));
  end;

begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Check(TAtlasAiError.NoKey, 'kein Schlüssel hinterlegt');
    Check(TAtlasAiError.Unauthorized, 'Schlüssel abgelehnt');
    Check(TAtlasAiError.Unreachable, 'Anbieter nicht erreichbar');
    Check(TAtlasAiError.Timeout, 'keine Antwort in der Zeitgrenze');
    Check(TAtlasAiError.ModelMissing, 'Modell beim Anbieter unbekannt');
    Check(TAtlasAiError.RateLimited, 'Anbieter ausgelastet oder Grenze erreicht');
    Check(TAtlasAiError.ServerError, 'Fehler beim Anbieter');
    Check(TAtlasAiError.BadAnswer, 'Antwort nicht lesbar');
    Check(TAtlasAiError.Cancelled, 'abgebrochen');
    Check(TAtlasAiError.Refused, 'Anbieter hat die Antwort verweigert');
    Check(TAtlasAiError.Rejected, 'Anfrage vom Anbieter abgelehnt');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAiErrorTextsTests);

end.
