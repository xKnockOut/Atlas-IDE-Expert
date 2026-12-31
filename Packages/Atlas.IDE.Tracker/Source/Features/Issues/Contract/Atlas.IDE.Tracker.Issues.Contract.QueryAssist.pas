/// <summary>Vertrag der Hilfe beim Tippen von Abfragen (#2438): Vorschläge und Fehlerstellen.</summary>
/// <remarks>
/// Der Anbieter antwortet auf einen Text mit Einfügemarke
/// (IAtlasTrackerQueryAssist): YouTrack fragt den Server, GitHub kennt seine
/// Qualifizierer selbst. Die Eingabefelder fragen nicht den Anbieter, sondern
/// IAtlasQueryAssist; die Umsetzung fragt im Hintergrund, bricht eine laufende
/// Anfrage bei der nächsten ab und antwortet im Hauptthread.
/// Alle Stellen zählen ab 0, ein Ende liegt hinter dem letzten Zeichen.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Access;

type
  /// <summary>Stelle im Text einer Abfrage.</summary>
  TAtlasQueryRange = record
    /// <summary>Erstes Zeichen, ab 0.</summary>
    Start: Integer;
    /// <summary>Anzahl der Zeichen.</summary>
    Length: Integer;
    /// <summary>Stelle ab AStart mit ALength Zeichen.</summary>
    class function Create(AStart, ALength: Integer): TAtlasQueryRange; static;
    /// <summary>Zeichen hinter der Stelle.</summary>
    function Finish: Integer;
  end;

  /// <summary>Ein Vorschlag und die Stelle, die er ersetzt.</summary>
  TAtlasQuerySuggestion = record
    /// <summary>Vorgeschlagenes Wort, z. B. „Offen“.</summary>
    Option: string;
    /// <summary>Erklärung dazu; '' ohne.</summary>
    Description: string;
    /// <summary>Wird vor dem Wort eingefügt, z. B. eine geschweifte Klammer.</summary>
    Prefix: string;
    /// <summary>Wird hinter dem Wort eingefügt.</summary>
    Suffix: string;
    /// <summary>Stelle im Text, die der Vorschlag ersetzt.</summary>
    Completion: TAtlasQueryRange;
    /// <summary>Einfügemarke im ergänzten Text; -1 = hinter dem Eingefügten.</summary>
    Caret: Integer;
    /// <summary>Vorschlag AOption an der Stelle ACompletion, Einfügemarke dahinter.</summary>
    class function Create(const AOption, ADescription: string; const ACompletion: TAtlasQueryRange):
      TAtlasQuerySuggestion; static;
    /// <summary>Was in den Text kommt: Prefix, Option und Suffix.</summary>
    function Inserted: string;
    /// <summary>AText mit dem Vorschlag statt seiner Stelle; ACaret = Einfügemarke danach. Stellen und Einfügemarken
    /// außerhalb des Textes werden begrenzt.</summary>
    function ApplyTo(const AText: string; out ACaret: Integer): string;
  end;

  /// <summary>Antwort auf einen Text mit Einfügemarke.</summary>
  TAtlasQueryAnswer = record
    /// <summary>Text, zu dem die Antwort gehört.</summary>
    Text: string;
    /// <summary>Einfügemarke, zu der die Vorschläge gehören.</summary>
    Caret: Integer;
    /// <summary>Vorschläge in der Reihenfolge des Trackers.</summary>
    Suggestions: TArray<TAtlasQuerySuggestion>;
    /// <summary>Stellen, die der Tracker nicht versteht.</summary>
    Errors: TArray<TAtlasQueryRange>;
    /// <summary>Antwort ohne Vorschläge und Fehler zu AText.</summary>
    class function None(const AText: string; ACaret: Integer): TAtlasQueryAnswer; static;
    /// <summary>Steht die Einfügemarke in einem Wort oder direkt hinter „:“ bzw. „: “? Nur dort ergänzen die
    /// Vorschläge etwas Begonnenes; sonst wären sie ein neues Wort.</summary>
    function CompletesWord: Boolean;
  end;

  /// <summary>Nimmt die Antwort im Hauptthread entgegen.</summary>
  TAtlasQueryAnswerProc = reference to procedure(const AAnswer: TAtlasQueryAnswer);

  /// <summary>Vorschläge und Fehler eines Anbieters (optional, über Supports); läuft im Hintergrund.</summary>
  IAtlasTrackerQueryAssist = interface
    ['{D40A8E17-96B3-4C52-A1FE-58C7203B9E6D}']
    /// <summary>Antwort zu AText mit Einfügemarke ACaret (ab 0) im Projekt von ACall. Stellen beziehen sich auf
    /// AText, auch wenn der Anbieter mehr sendet.</summary>
    function AssistQuery(const ACall: TAtlasTrackerCall; const AText: string; ACaret: Integer;
      out AAnswer: TAtlasQueryAnswer; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Hilfe für ein Eingabefeld; höchstens eine Anfrage läuft.</summary>
  IAtlasQueryAssist = interface
    ['{2C65B9F3-0E7D-4B18-93A4-F1D86E5C7A02}']
    /// <summary>Fragt zu AText beim Tracker ATarget; eine laufende Anfrage endet ohne Antwort. ADone läuft im
    /// Hauptthread und nur, wenn eine Antwort kam: ohne Verbindung geschieht nichts.</summary>
    procedure Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
      const ADone: TAtlasQueryAnswerProc);
    /// <summary>Verwirft die laufende Anfrage; ihre Antwort kommt nicht mehr an.</summary>
    procedure Cancel;
  end;

  /// <summary>Führt AWork aus.</summary>
  TAtlasQueryAssistStart = reference to procedure(const AWork: TProc);

  /// <summary>Was die Hilfe von außen braucht; die Shell setzt es.</summary>
  TAtlasQueryAssistHooks = record
    /// <summary>Anbieter zum Namen ("youtrack"); nil bei fremden.</summary>
    Provider: TAtlasTrackerProviderHook;
    /// <summary>Neuer Transport mit dem Token aus dem Anmeldespeicher, ohne Dialog; nil ohne Token.</summary>
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Startet eine Anfrage; nil = im Hintergrundthread (Tests: ohne Thread).</summary>
    Start: TAtlasQueryAssistStart;
  end;

  /// <summary>Gemeinsame Hilfe der Eingabefelder für Abfragen. Nur im Hauptthread.</summary>
  IAtlasQueryAssistSource = interface
    ['{3E70B9D4-8C1F-4A56-92E3-D5F6A10B7C48}']
    /// <summary>Hilfe für ein Eingabefeld; nil mit issues.queryAssist aus.</summary>
    function Offered: IAtlasQueryAssist;
    /// <summary>Laufende Fragen abbrechen; danach antwortet die Hilfe nicht mehr.</summary>
    procedure Stop;
  end;

implementation

uses
  System.Math,
  System.Character;

const
  /// <summary>Zeichen, die außer Buchstaben und Ziffern zu einem Wort gehören oder eines beginnen.</summary>
  cWordChars = '_-@#.{:';

{ TAtlasQueryRange }

class function TAtlasQueryRange.Create(AStart, ALength: Integer): TAtlasQueryRange;
begin
  Result.Start := AStart;
  Result.Length := ALength;
end;

function TAtlasQueryRange.Finish: Integer;
begin
  Result := Start + Length;
end;

{ TAtlasQuerySuggestion }

class function TAtlasQuerySuggestion.Create(const AOption, ADescription: string;
  const ACompletion: TAtlasQueryRange): TAtlasQuerySuggestion;
begin
  Result.Option := AOption;
  Result.Description := ADescription;
  Result.Prefix := '';
  Result.Suffix := '';
  Result.Completion := ACompletion;
  Result.Caret := -1;
end;

function TAtlasQuerySuggestion.Inserted: string;
begin
  Result := Prefix + Option + Suffix;
end;

function TAtlasQuerySuggestion.ApplyTo(const AText: string; out ACaret: Integer): string;
var
  mStart, mFinish: Integer;
begin
  mStart := EnsureRange(Completion.Start, 0, Integer(Length(AText)));
  mFinish := EnsureRange(Completion.Finish, mStart, Integer(Length(AText)));
  Result := Copy(AText, 1, mStart) + Inserted + Copy(AText, mFinish + 1, MaxInt);
  ACaret := Caret;
  if ACaret < 0 then
  begin
    ACaret := mStart + Length(Inserted);
  end;
  ACaret := Min(ACaret, Integer(Length(Result)));
end;

{ TAtlasQueryAnswer }

class function TAtlasQueryAnswer.None(const AText: string; ACaret: Integer): TAtlasQueryAnswer;
begin
  Result.Text := AText;
  Result.Caret := ACaret;
  Result.Suggestions := nil;
  Result.Errors := nil;
end;

function TAtlasQueryAnswer.CompletesWord: Boolean;
var
  mBefore: Char;
begin
  Result := (Caret >= 1) and (Caret <= Length(Text));
  if Result then
  begin
    mBefore := Text[Caret];
    Result := mBefore.IsLetterOrDigit or (Pos(mBefore, cWordChars) > 0) or
      ((mBefore = ' ') and (Caret > 1) and (Text[Caret - 1] = ':'));
  end;
end;

end.
