unit Atlas.IDE.Editor.Structure.Hosting.PairsCatchUp;

// Nachholen der Klammer- und Blockpaare (#514) ohne VCL und Open Tools API: Passt ein Textlauf oder eine Zeile
// beim Zeichnen nicht zur Analyse, lässt Atlas sie ungefärbt (sonst landeten Paarfarben in fremden Zeilen). Das
// geschieht, wenn die IDE Zeilen zeichnet, bevor die Analyse den neuen Text kennt oder während sie Zeilennummern
// noch verschoben meldet, etwa direkt nach dem Einfügen mehrerer Zeilen über einen Schreiber (/helper). Ohne
// weiteres Neuzeichnen blieben diese Zeilen bis zum nächsten Bildlauf ungefärbt. Deshalb wird nach einer solchen
// Abweichung der Editor einmal neu gezeichnet, höchstens einmal je Stand der Analyse, damit eine Zeile, die nie
// passt, keine Schleife auslöst. Zeichnen und Einreihen bleiben in
// Atlas.IDE.Editor.Structure.Hosting.Pairs.

interface

type
  /// <summary>Default(TAtlasPairsCatchUp): für den aktuellen Stand noch nicht neu gezeichnet.</summary>
  TAtlasPairsCatchUp = record
  private
    FRepainted: Boolean;
  public
    /// <summary>Die Analyse hat einen neuen Text gelesen.</summary>
    procedure Analyzed;
    /// <summary>Ein Lauf oder eine Zeile passte nicht zur Analyse: True, wenn für diesen Stand noch nicht neu
    /// gezeichnet wurde (der Aufrufer lässt den Editor dann neu zeichnen).</summary>
    function RepaintAfterMismatch: Boolean;
  end;

implementation

procedure TAtlasPairsCatchUp.Analyzed;
begin
  FRepainted := False;
end;

function TAtlasPairsCatchUp.RepaintAfterMismatch: Boolean;
begin
  Result := not FRepainted;
  FRepainted := True;
end;

end.
