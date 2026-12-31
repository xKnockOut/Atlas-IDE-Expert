/// <summary>Texte zu den Fehlern der KI-Anbieter für Schattentext, Text für andere Module und die Proben der
/// Optionsseite.</summary>
/// <remarks>
/// Texte zu den Fehlern der KI-Anbieter (TAtlasAiError) für Schattentext, Text für andere Module und die Proben der
/// Optionsseite. Steht für sich, damit die Adapter des Moduls einander nicht einbinden.</remarks>
unit Atlas.IDE.Assistants.Ai.Internals.Errors;

interface

uses
  Atlas.IDE.Assistants.Ai.Contract;

type
  TAtlasAiErrorTexts = record
  public
    /// <summary>Text zum Fehler AError; '' ohne Fehler.</summary>
    class function Text(AError: TAtlasAiError): string; static;
  end;

implementation

uses
  Atlas.IDE.Assistants.Ai.Internals.Texts;

{ TAtlasAiErrorTexts }

class function TAtlasAiErrorTexts.Text(AError: TAtlasAiError): string;
begin
  case AError of
    TAtlasAiError.NoKey:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorNoKey);
    TAtlasAiError.Unreachable:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorUnreachable);
    TAtlasAiError.Timeout:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorTimeout);
    TAtlasAiError.Unauthorized:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorUnauthorized);
    TAtlasAiError.ModelMissing:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorModelMissing);
    TAtlasAiError.RateLimited:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorRateLimited);
    TAtlasAiError.ServerError:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorServerError);
    TAtlasAiError.BadAnswer:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorBadAnswer);
    TAtlasAiError.Cancelled:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorCancelled);
    TAtlasAiError.Refused:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorRefused);
    TAtlasAiError.Rejected:
      Result := TAtlasAiStrings.Text(TAtlasAiTextId.AiErrorRejected);
  else
    Result := '';
  end;
end;

end.
