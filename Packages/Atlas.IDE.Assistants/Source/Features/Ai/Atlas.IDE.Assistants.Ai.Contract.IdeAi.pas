/// <summary>Vertrag zwischen dem Modul KI-Assistenten und den Adaptern über ToolsAPI.AI (Smart CodeInsight).</summary>
/// <remarks>
/// Vertrag zwischen dem Modul KI-Assistenten und den Adaptern über ToolsAPI.AI (Smart CodeInsight, #2744, #2745):
/// - TAtlasIdeAiProvider und IAtlasIdeAiEngine: Anbieter der IDE und Anfragen an sie (#2744); der Adapter
///   Atlas.IDE.Assistants.Ai.Hosting.IdeProviders setzt sie über ToolsAPI.AI um, Tests fälschen sie.
/// - IAtlasIdeAiAnswers: ein Notifier der IDE, wie die Brücke Atlas.IDE.Assistants.Ai.IdeBridge ihn sieht (#2745); der
///   Adapter Atlas.IDE.Assistants.Ai.Hosting.IdePlugin reicht die Rückmeldungen an IOTAAIServicesNotifier weiter.
/// - IAtlasIdeAiBridge: der eigene Anbieter als Anbieter der IDE (#2745), wie der Adapter ihn sieht; die Brücke
///   setzt ihn um, die Composition reicht ihn dem Adapter.
/// Nur Records und Interfaces.</remarks>
unit Atlas.IDE.Assistants.Ai.Contract.IdeAi;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Funktionen eines Anbieters der IDE, soweit Atlas sie nutzt oder anbietet.</summary>
  TAtlasIdeAiFeature = (Chat, Instruction, ListModels);
{$SCOPEDENUMS OFF}
  TAtlasIdeAiFeatures = set of TAtlasIdeAiFeature;

  /// <summary>Ein Anbieter der IDE.</summary>
  TAtlasIdeAiProvider = record
    Name: string;
    Enabled: Boolean;
    Features: TAtlasIdeAiFeatures;
    /// <summary>Aktiv und kann Text beantworten (Anweisung oder Chat).</summary>
    function Usable: Boolean;
    /// <summary>Anbieter der IDE aus Name, aktiv und Funktionen.</summary>
    class function Make(const AName: string; AEnabled: Boolean; AFeatures: TAtlasIdeAiFeatures):
      TAtlasIdeAiProvider; static;
  end;

  /// <summary>Anbieter der IDE samt Anfragen; Adapter über ToolsAPI.AI, in Tests gefälscht. Alle Aufrufe im
  /// Hauptthread.</summary>
  IAtlasIdeAiEngine = interface
    ['{B3C5E2A7-6D41-4F98-9A0E-2C7F15D8B640}']
    /// <summary>Anbieter der IDE mit Status und Funktionen.</summary>
    function Providers: TArray<TAtlasIdeAiProvider>;
    /// <summary>Anweisung an den Anbieter AName. Ergebnis: Kennung der Anfrage, '' wenn der Anbieter fehlt oder
    /// ablehnt. Die Antwort kommt über den Rückruf, den der Adapter beim Anlegen bekam.</summary>
    function Instruction(const AName, AInput, AInstruction: string): string;
    /// <summary>Frage an den Anbieter AName; Ergebnis wie bei Instruction.</summary>
    function Chat(const AName, AQuestion: string): string;
    /// <summary>Alle laufenden Anfragen des Anbieters AName abbrechen (die IDE kennt keinen Abbruch je Anfrage).
    /// </summary>
    procedure Cancel(const AName: string);
  end;

  /// <summary>Ein Notifier der IDE, wie die Brücke ihn sieht.</summary>
  IAtlasIdeAiAnswers = interface
    ['{6A1F0C93-2E57-4B8D-A4C6-93D7E05B21F8}']
    /// <summary>Antwort AText zur Anfrage AId.</summary>
    procedure Answer(const AText, AId: string);
    /// <summary>Fehler AText zur Anfrage AId.</summary>
    procedure Error(const AText, AId: string);
    /// <summary>Liste der Modelle AModels zur Anfrage AId.</summary>
    procedure Models(const AModels: TArray<string>; const AId: string);
  end;

  /// <summary>Der eigene Anbieter als Anbieter der IDE (#2745). Jede Anfrage liefert sofort eine Kennung, die
  /// Antwort geht später an alle Notifier. Alle Aufrufe im Hauptthread.</summary>
  IAtlasIdeAiBridge = interface
    ['{8A722486-4FE1-40DE-A89C-5A7FA671A9B3}']
    /// <summary>„Atlas (&lt;Anbieter, Modell&gt;)“.</summary>
    function Name: string;
    /// <summary>Ist der eigene Anbieter eingerichtet?</summary>
    function Enabled: Boolean;
    /// <summary>Funktionen, die der Eintrag anbietet.</summary>
    function Features: TAtlasIdeAiFeatures;
    /// <summary>Chat-Frage AQuestion stellen; Ergebnis ist die Kennung der Anfrage, die Antwort kommt über die
    /// Notifier.</summary>
    function Chat(const AQuestion: string): string;
    /// <summary>Eingabe AInput mit Anweisung AInstruction schicken; Ergebnis ist die Kennung der Anfrage.</summary>
    function Instruction(const AInput, AInstruction: string): string;
    /// <summary>Modelle des Anbieters abrufen; Ergebnis ist die Kennung der Anfrage.</summary>
    function LoadModels: string;
    /// <summary>Bricht alle laufenden Anfragen ab.</summary>
    procedure Cancel;
    /// <summary>Notifier ANotifier anmelden; Ergebnis ist sein Index.</summary>
    function AddNotifier(const ANotifier: IAtlasIdeAiAnswers): Integer;
    /// <summary>Notifier mit dem Index AIndex abmelden.</summary>
    procedure RemoveNotifier(AIndex: Integer);
    /// <summary>Bricht ab und trennt die Notifier: Danach erreicht nichts mehr die IDE (Regel 3).</summary>
    procedure Stop;
    /// <summary>Anfragen ohne Antwort.</summary>
    function OpenCount: Integer;
  end;

implementation

{ TAtlasIdeAiProvider }

function TAtlasIdeAiProvider.Usable: Boolean;
begin
  Result := Enabled and ((TAtlasIdeAiFeature.Instruction in Features) or (TAtlasIdeAiFeature.Chat in Features));
end;

class function TAtlasIdeAiProvider.Make(const AName: string; AEnabled: Boolean; AFeatures: TAtlasIdeAiFeatures):
  TAtlasIdeAiProvider;
begin
  Result := Default(TAtlasIdeAiProvider);
  Result.Name := AName;
  Result.Enabled := AEnabled;
  Result.Features := AFeatures;
end;

end.
