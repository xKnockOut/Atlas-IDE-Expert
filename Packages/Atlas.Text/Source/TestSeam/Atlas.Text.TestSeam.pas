/// <summary>Attribut [TestSeam]: kennzeichnet Methoden und Eigenschaften, die nur wegen der Tests öffentlich sind
/// oder nur von ihnen benutzt werden (#4368).</summary>
/// <remarks>Ein Kommentar allein („für Tests“) ist für Werkzeuge unsichtbar. Mitglieder mit Attribut gelten für
/// unused-public-member als verwendet, auch wenn testsCountAsUse = false Verwendungen aus Tests nicht zählt.
/// Tools/Check-DocComments.ps1 verlangt es, wo die Doku ein Mitglied als Testnaht nennt.</remarks>
unit Atlas.Text.TestSeam;

interface

type
  /// <summary>Kennzeichnet ein Mitglied, das Produktivcode nicht benutzen soll. Ohne Wirkung zur Laufzeit.</summary>
  TestSeamAttribute = class(TCustomAttribute)
  end;

implementation

end.
