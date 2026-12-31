/// <summary>Datei mit Ausnahmen des Designers neben den Formularen (.atlas-nearalign.json,
/// .atlas-labelpairs.json).</summary>
/// <remarks>Eine Datei, die sich nicht lesen lässt, wird nie überschrieben; unbrauchbarer Inhalt liegt danach als
/// .defekt daneben (TAtlasDataFile).</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ExceptionFile;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.NearAlign;

type
  /// <summary>Ausnahmen aus einer Datei, mit Schreibschutz nach einem Lesefehler.</summary>
  TAtlasExceptionFile = record
  private
    FFileName: string;
    FKind: string;
    FKept: string;
    FItems: IAtlasNearExceptions;
  public
    /// <summary>Liest AFileName in die leere Liste AItems; ohne lesbare Datei bleibt sie leer. AKind benennt die Datei
    /// im Protokoll.</summary>
    class function Open(const AFileName, AKind: string;
      const AItems: IAtlasNearExceptions): TAtlasExceptionFile; static;
    /// <summary>Schreibt geänderte Ausnahmen. False, wenn das nicht ging; AReason ist dann der Grund für die Meldung.
    /// </summary>
    function Save(out AReason: string): Boolean;
    /// <summary>Ausnahmen der Datei.</summary>
    property Items: IAtlasNearExceptions read FItems;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

{ TAtlasExceptionFile }

class function TAtlasExceptionFile.Open(const AFileName, AKind: string;
  const AItems: IAtlasNearExceptions): TAtlasExceptionFile;
begin
  Result := Default(TAtlasExceptionFile);
  Result.FFileName := AFileName;
  Result.FKind := AKind;
  Result.FItems := AItems;
  TAtlasDataFile.LoadInto(AFileName, AKind,
    function(const AText: string): Boolean
    begin
      Result := AItems.LoadJson(AText);
    end,
    procedure
    begin
      AItems.LoadJson('');
    end, Result.FKept);
end;

function TAtlasExceptionFile.Save(out AReason: string): Boolean;
begin
  AReason := '';
  if not FItems.Changed then
  begin
    Exit(True);
  end;
  try
    Result := TAtlasDataFile.WriteUnlessKept(FFileName, FKept, FItems.ToJson);
    if Result then
    begin
      FItems.Changed := False;
    end
    else
    begin
      AReason := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerExceptionsKept);
    end;
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(FKind, E);
      AReason := E.Message;
      Result := False;
    end;
  end;
end;

end.
