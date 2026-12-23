/// <summary>Entscheidungen von „Warum bin ich hier?“ und der Vorhersage außerhalb der Blöcke, ohne IDE
/// prüfbar.</summary>
/// <remarks>
/// Entscheidungen von „Warum bin ich hier?“ (#1878) und der Vorhersage (#2169) außerhalb der Blöcke, ohne IDE
/// prüfbar (#1967): welcher Teil als Nächstes ausgewertet wird, was am Zeilenende steht und was ein Klick auf den
/// Text tut. Atlas.IDE.Debugger.Debug.Hosting.WhyHere fragt Debugger, Server und Editor.</remarks>
unit Atlas.IDE.Debugger.Debug.WhyHereFlow;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.WhyHere;

{$SCOPEDENUMS ON}

type
  TAtlasWhyHereClick = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereClick;

  TAtlasWhyHereFlow = class
  public
    /// <summary>Nächster Teil zum Auswerten: erst „Warum bin ich hier?“ (AWhy), dann die Vorhersage
    /// (AForecast, AIsForecast = True). False, wenn nichts mehr aussteht.</summary>
    class function NextOf(const AWhy: IAtlasWhyHere; const AForecast: IAtlasForecast; out ARef: TAtlasWhyHereRef;
      out AIsForecast: Boolean): Boolean; static;
    /// <summary>Text am Zeilenende: „Warum bin ich hier?“, dann die Vorhersage; '' ohne beide.</summary>
    class function LineText(const AWhyText, AForecastText: string): string; static;
    /// <summary>Aufrufe gehen vor (Rückfrage), sonst das Menü der Vorhersage, wenn die Zeile eine hat.</summary>
    class function Click(ACallCount: Integer; const AForecastText: string): TAtlasWhyHereClick; static;
    /// <summary>Hinweis AText der Vorhersage in Zeile ALine von AFileName; '', solange ACovered für sie zutrifft: Dort
    /// steht das Ergebnis schon bei der zerlegten Bedingung (#3927). ACovered darf fehlen.</summary>
    class function ForecastText(const AText: string; const ACovered: TAtlasWhyHereCovered; const AFileName: string;
      ALine: Integer): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasWhyHereFlow }

class function TAtlasWhyHereFlow.NextOf(const AWhy: IAtlasWhyHere; const AForecast: IAtlasForecast;
  out ARef: TAtlasWhyHereRef; out AIsForecast: Boolean): Boolean;
begin
  AIsForecast := False;
  Result := AWhy.NextPending(ARef);
  if not Result then
  begin
    AIsForecast := True;
    Result := AForecast.NextPending(ARef);
  end;
end;

class function TAtlasWhyHereFlow.LineText(const AWhyText, AForecastText: string): string;
begin
  Result := Trim(AWhyText + '  ' + AForecastText);
end;

class function TAtlasWhyHereFlow.Click(ACallCount: Integer; const AForecastText: string): TAtlasWhyHereClick;
begin
  if ACallCount > 0 then
  begin
    Result := TAtlasWhyHereClick.Calls;
  end
  else if AForecastText <> '' then
  begin
    Result := TAtlasWhyHereClick.Forecast;
  end
  else
  begin
    Result := TAtlasWhyHereClick.None;
  end;
end;

class function TAtlasWhyHereFlow.ForecastText(const AText: string; const ACovered: TAtlasWhyHereCovered;
  const AFileName: string; ALine: Integer): string;
begin
  Result := AText;
  if (AText <> '') and Assigned(ACovered) and ACovered(AFileName, ALine) then
  begin
    Result := '';
  end;
end;

end.
