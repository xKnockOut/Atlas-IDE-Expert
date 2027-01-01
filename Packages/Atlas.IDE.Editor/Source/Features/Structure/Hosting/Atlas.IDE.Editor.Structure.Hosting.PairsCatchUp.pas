/// <summary>Nachholen der Klammer- und Blockpaare (#514), wenn ein Lauf beim Zeichnen nicht zur Analyse
/// passt.</summary>
/// <remarks>
/// Ohne VCL und Open Tools API; das Neuzeichnen reicht der Aufrufer. Passt ein Textlauf oder eine Zeile beim Zeichnen
/// nicht zur Analyse, lässt Atlas sie ungefärbt (sonst
/// landeten Paarfarben in fremden Zeilen). Das geschieht, wenn die IDE Zeilen zeichnet, bevor die Analyse den neuen
/// Text kennt oder während sie Zeilennummern noch verschoben meldet, etwa direkt nach dem Einfügen mehrerer Zeilen
/// über einen Schreiber (/helper). Ohne weiteres Neuzeichnen blieben diese Zeilen bis zum nächsten Bildlauf
/// ungefärbt. Deshalb wird nach einer solchen Abweichung der Editor einmal neu gezeichnet, höchstens einmal je Stand
/// der Analyse, damit eine Zeile, die nie passt, keine Schleife auslöst. Eingereiht wird über TAtlasMainThread, nach
/// dem laufenden Zeichnen; das Zeichnen bleibt in Atlas.IDE.Editor.Structure.Hosting.Pairs.</remarks>
unit Atlas.IDE.Editor.Structure.Hosting.PairsCatchUp;

interface

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.MainThread;

type
  /// <summary>Nachholen für einen Zeichner; gehört ihm.</summary>
  TAtlasPairsCatchUp = class
  private
    /// <summary>Für den aktuellen Stand wurde schon neu gezeichnet.</summary>
    FRepainted: Boolean;
    /// <summary>Ein nachgeholtes Neuzeichnen steht schon in der Warteschlange.</summary>
    FPending: Boolean;
    /// <summary>Gilt, solange das Objekt lebt; das wartende Neuzeichnen prüft es.</summary>
    FAlive: IAtlasRequestAlive;
  public
    /// <summary>Für den aktuellen Stand noch nicht neu gezeichnet. Ein Neuzeichnen, das beim Abmelden des Moduls
    /// verworfen wurde, hält ein neues Objekt nicht auf (#3926).</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Die Analyse hat einen neuen Text gelesen.</summary>
    procedure Analyzed;
    /// <summary>Ein Lauf oder eine Zeile passte nicht zur Analyse: True, wenn für diesen Stand noch nicht neu
    /// gezeichnet wurde (der Aufrufer lässt den Editor dann neu zeichnen).</summary>
    function RepaintAfterMismatch: Boolean;
    /// <summary>Wie RepaintAfterMismatch; bei True ARepaint nach dem laufenden Zeichnen einreihen (höchstens ein
    /// Eintrag wartet). ARepaint fängt kein Objekt ein: Es läuft auch, wenn dieses hier inzwischen frei ist.</summary>
    procedure Mismatched(const ARepaint: TThreadProcedure);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasPairsCatchUp }

constructor TAtlasPairsCatchUp.Create;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
end;

destructor TAtlasPairsCatchUp.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  inherited Destroy;
end;

procedure TAtlasPairsCatchUp.Analyzed;
begin
  FRepainted := False;
end;

function TAtlasPairsCatchUp.RepaintAfterMismatch: Boolean;
begin
  Result := not FRepainted;
  FRepainted := True;
end;

procedure TAtlasPairsCatchUp.Mismatched(const ARepaint: TThreadProcedure);
var
  mAlive: IAtlasRequestAlive;
begin
  if not RepaintAfterMismatch or FPending then
  begin
    Exit;
  end;
  FPending := True;
  mAlive := FAlive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Pairs,
    procedure
    begin
      if mAlive.Alive then
      begin
        FPending := False;
      end;
      ARepaint;
    end);
end;

end.
