/// <summary>Schreibt mehrere Dateien als Ganzes und setzt bei einem Fehler die schon geschriebenen zurück (#1352,
/// #61).</summary>
/// <remarks>
/// Mehrere Dateien auf einmal schreiben, alles oder nichts: Scheitert eine, werden die schon geschriebenen auf ihren
/// alten Text zurückgesetzt. Gemeinsam für die Sammelkorrektur (#1352) und die schreibenden MCP-Werkzeuge
/// (#61).</remarks>
unit Atlas.Common.Documents.FileBatch;

interface

uses
  System.SysUtils;

type
  /// <summary>Schreibt AText nach AFileName (Kodierung und Zeilenenden erhalten); Fehler als Exception.</summary>
  TFileBatchWrite = reference to procedure(const AFileName, AText: string);

  EFileBatchWrite = class(Exception);

  TFileBatch = record
    /// <summary>ANewTexts[i] nach ANames[i] schreiben, alle oder keine: Scheitert eine Datei, werden die schon
    /// geschriebenen auf AOldTexts zurückgesetzt und EFileBatchWrite ausgelöst. Liefert die Anzahl der Dateien.
    /// </summary>
    class function WriteAll(const ANames, AOldTexts, ANewTexts: TArray<string>; const AWrite: TFileBatchWrite):
      Integer; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TFileBatchText = (WriteFailed, NotRestored);

const
  cTexts: array[TFileBatchText] of TAtlasText = (
    (De: 'Schreiben fehlgeschlagen (%s); alle Dateien zurückgesetzt.'; En: 'Writing failed (%s); all files restored.'),
    (De: 'Schreiben fehlgeschlagen (%s); nicht zurückgesetzt: %s.';
     En: 'Writing failed (%s); not restored: %s.'));

{$SCOPEDENUMS OFF}

{ TFileBatch }

class function TFileBatch.WriteAll(const ANames, AOldTexts, ANewTexts: TArray<string>;
  const AWrite: TFileBatchWrite): Integer;
var
  mIndex, mWritten: Integer;
  mKept: TArray<string>;
  mMessage: string;
begin
  mWritten := 0;
  mKept := nil;
  try
    for mIndex := 0 to High(ANames) do
    begin
      AWrite(ANames[mIndex], ANewTexts[mIndex]);
      Inc(mWritten);
    end;
  except
    on E: Exception do
    begin
      // Alles oder nichts: schon geschriebene Dateien zurücksetzen.
      for mIndex := mWritten - 1 downto 0 do
        try
          AWrite(ANames[mIndex], AOldTexts[mIndex]);
        except
          // Zurücksetzen nach Kräften; gemeldet wird der erste Fehler, dazu die Dateien mit dem neuen Text.
          // lsp-ignore: catch-all-without-raise -- Zurücksetzen nach Kräften; der erste Fehler wird ausgelöst
          on Exception do
            mKept := mKept + [ANames[mIndex]];
        end;
      mMessage := cTexts[TFileBatchText.WriteFailed].Fmt([E.Message]);
      if mKept <> nil then
      begin
        mMessage := cTexts[TFileBatchText.NotRestored].Fmt([E.Message, string.Join(', ', mKept)]);
      end;
      Exception.RaiseOuterException(EFileBatchWrite.Create(mMessage));
    end;
  end;
  Result := mWritten;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Documents.FileBatch', cTexts);

end.
