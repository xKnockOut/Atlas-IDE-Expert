/// <summary>Rückfragen von KI-Assistenten zwischen Eingang und Fenster: Frage, gewählte Antwort und Fenster als
/// Vertrag.</summary>
/// <remarks>
/// Rückfragen von KI-Assistenten (#2620) zwischen Eingang und Fenster: die Frage als Datensatz, die gewählte Antwort
/// und das Fenster als Vertrag. Den Eingang (Atlas.IDE.Assistants.Access.Internals.QuestionIntake) kennt das Fenster
/// nicht; es meldet Antwort, „Später“ und „Abbrechen“ über die Methodenreferenzen, mit denen die Shell es
/// erzeugt.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.Questions;

interface

uses
  System.SysUtils;

type
  TAtlasQuestion = record
  public const
    /// <summary>Chosen: Nummer der eigenen Antwort statt einer Option.</summary>
    cOwnAnswer = -1;
  public
    /// <summary>Name des Auftrags ohne Endung.</summary>
    Id: string;
    Question: string;
    /// <summary>Antworten zur Auswahl; leer = nur freier Text.</summary>
    Options: TArray<string>;
    /// <summary>Freie Antwort erlaubt (immer, wenn es keine Optionen gibt).</summary>
    AllowText: Boolean;
    TimeoutSeconds: Integer;
    /// <summary>clientInfo.name des MCP-Clients; '' unbekannt.</summary>
    Client: string;
    /// <summary>Kennung des MCP-Prozesses (#2616); '' unbekannt.</summary>
    Session: string;
    /// <summary>Ab hier wartet der MCP-Server nicht mehr (Tickzähler in ms).</summary>
    DeadlineMs: UInt64;
    /// <summary>Mit „Später“ zurückgestellt.</summary>
    Postponed: Boolean;
    /// <summary>Gewählte Antwort im Fenster: AOption ist die Nummer der Option, cOwnAnswer die eigene Antwort AText.
    /// False, wenn nichts gewählt oder die eigene Antwort leer oder nicht erlaubt ist.</summary>
    function Chosen(AOption: Integer; const AText: string; out AAnswer: string): Boolean;
  end;

  TAtlasQuestionAnswerProc = reference to procedure(const AId, AAnswer: string);
  TAtlasQuestionIdProc = reference to procedure(const AId: string);

  /// <summary>Fenster „KI-Assistent fragt“, nicht modal.</summary>
  IAtlasQuestionView = interface
    ['{F74A5BC3-4786-46F2-A7B5-27BC6C02F141}']
    /// <summary>AQuestion mit dem Titel ACaption zeigen (Inhalt neu); AWaiting: so viele Fragen warten danach noch.
    /// </summary>
    procedure ShowQuestion(const AQuestion: TAtlasQuestion; const ACaption: string; AWaiting: Integer);
    /// <summary>„Danach warten noch n Fragen“ nachführen, ohne die Auswahl anzutasten.</summary>
    procedure SetWaiting(AWaiting: Integer);
    /// <summary>Fenster verbergen.</summary>
    procedure Hide;
    /// <summary>Ist das Fenster sichtbar?</summary>
    function Visible: Boolean;
    /// <summary>Kennung der gezeigten Frage; '' ohne.</summary>
    function ShownId: string;
  end;

  /// <summary>Legt das Fenster an; AOnAnswer, AOnLater und AOnCancel bekommen die Kennung der Frage.</summary>
  TAtlasQuestionViewFactory = reference to function(const AOnAnswer: TAtlasQuestionAnswerProc;
    const AOnLater, AOnCancel: TAtlasQuestionIdProc): IAtlasQuestionView;

implementation

{ TAtlasQuestion }

function TAtlasQuestion.Chosen(AOption: Integer; const AText: string; out AAnswer: string): Boolean;
begin
  AAnswer := '';
  if (AOption >= 0) and (AOption <= High(Options)) then
  begin
    AAnswer := Options[AOption];
  end
  else if (AOption = cOwnAnswer) and AllowText then
  begin
    AAnswer := Trim(AText);
  end;
  Result := AAnswer <> '';
end;

end.
