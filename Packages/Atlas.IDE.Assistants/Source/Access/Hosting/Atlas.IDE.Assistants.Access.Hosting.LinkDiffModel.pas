/// <summary>Vergleich eines Vorschlags der Assistenten-Kopplung ohne Fenster: Titel, Zeilen und Sperre der
/// Entscheidung.</summary>
/// <remarks>
/// Vergleich eines Vorschlags der Assistenten-Kopplung (#2377) ohne Fenster (#3990): Titel und Zeilen des
/// vereinigten Unterschieds (ohne Unterschied ein Hinweis) und die Sperre, dass das Fenster nur einmal entscheidet,
/// bis die Kopplung es wieder freigibt. Das Fenster (Atlas.IDE.Assistants.Access.Hosting.LinkDiffView) zeigt nur
/// an.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LinkDiffModel;

interface

type
  TAtlasLinkDiffModel = class
  public const
    /// <summary>Zeilen Umgebung um jede Änderung.</summary>
    cContextLines = 3;
  public
    /// <summary>Dateiname ohne Pfad, wie ihn Titel und Kopf des Unterschieds nennen.</summary>
    class function FileTitle(const AFileName: string): string; static;
    /// <summary>Titel des Fensters: „Vorschlag des Assistenten: Datei“.</summary>
    class function Caption(const AFileName: string): string; static;
    /// <summary>Unterschied von AOld nach ANew (CRLF und LF gleich) für die Anzeige; ohne Unterschied ein Hinweis.
    /// </summary>
    class function Lines(const AFileName, AOld, ANew: string): TArray<string>; static;
  end;

  /// <summary>Eine Entscheidung je Vorschlag: Klick und Schließen danach melden nichts mehr, bis Reopen.</summary>
  TAtlasLinkDecisionGate = record
  private
    FDecided: Boolean;
  public
    /// <summary>True, wenn noch nicht entschieden war; danach gilt die Entscheidung.</summary>
    function TryDecide: Boolean;
    /// <summary>Entscheidung gilt nicht (Anwenden scheiterte): wieder offen.</summary>
    procedure Reopen;
    /// <summary>Ist schon entschieden?</summary>
    property Decided: Boolean read FDecided;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Diff,
  Atlas.IDE.Assistants.Access.Hosting.Texts;

{ TAtlasLinkDiffModel }

class function TAtlasLinkDiffModel.FileTitle(const AFileName: string): string;
begin
  Result := ExtractFileName(AFileName);
end;

class function TAtlasLinkDiffModel.Caption(const AFileName: string): string;
begin
  Result := TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LinkDiffTitle, [FileTitle(AFileName)]);
end;

class function TAtlasLinkDiffModel.Lines(const AFileName, AOld, ANew: string): TArray<string>;
begin
  Result := TTextDiff.Unified(AFileName, AFileName, AOld.Split([#13#10, #10]), ANew.Split([#13#10, #10]),
    cContextLines);
  if Length(Result) = 0 then
  begin
    Result := [TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDiffSame)];
  end;
end;

{ TAtlasLinkDecisionGate }

function TAtlasLinkDecisionGate.TryDecide: Boolean;
begin
  Result := not FDecided;
  FDecided := True;
end;

procedure TAtlasLinkDecisionGate.Reopen;
begin
  FDecided := False;
end;

end.
