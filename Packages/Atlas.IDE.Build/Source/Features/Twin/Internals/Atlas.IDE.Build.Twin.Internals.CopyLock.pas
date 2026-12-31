/// <summary>Sperre der Kopie des Arbeitsstands: Eine Kopie gehört genau einem Lauf des Bau-Zwillings.</summary>
/// <remarks>
/// Bau-Zwilling (#2303): Zwei IDEs mit derselben Arbeitskopie nehmen denselben Ordner für ihre Kopie. Ohne Sperre
/// ersetzte der Abgleich der zweiten die Dateien, aus denen die erste gerade baut.
/// - Die Sperre ist eine offene Datei neben dem Ordner der Kopie, kein Merker auf der Platte: Endet der Prozess, auch
///   unerwartet, schließt das Betriebssystem sie. Eine liegen gebliebene Datei sperrt nichts.
/// - Sie liegt neben der Kopie, nicht darin: Der Abgleich sieht sie nicht, und unter der Sperre lässt sich auch der
///   ganze Ordner löschen.
/// - Kindprozesse erben sie nicht: Das Handle ist nicht vererbbar, und TAtlasProcessLauncher gibt nur Ein- und Ausgabe
///   weiter.</remarks>
unit Atlas.IDE.Build.Twin.Internals.CopyLock;

interface

uses
  Atlas.Text.Files,
  Atlas.IDE.Build.Twin.Contract.Run;

type
  /// <summary>Nimmt und verwirft Sperren von Kopien.</summary>
  TAtlasTwinCopyLocks = class
  public const
    /// <summary>Endung der Sperrdatei; davor steht der Ordner der Kopie.</summary>
    cExtension = '.atlas-lock';
  public
    /// <summary>Sperrt die Kopie im Ordner ACopy, ohne zu warten; der Ordner selbst darf fehlen. ALock nur bei Opened,
    /// sonst nil; Locked = ein anderer Lauf hat sie. AError: Datei und Grund bei Failed, sonst ''.</summary>
    class function Take(const ACopy: string; out ALock: IAtlasTwinCopyLock; out AError: string): TTextExclusiveOpen;
      static;
    /// <summary>Gibt ALock frei und löscht die Sperrdatei der Kopie ACopy, die es nicht mehr gibt.</summary>
    class procedure Discard(const ACopy: string; const ALock: IAtlasTwinCopyLock); static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

type
  /// <summary>Sperre als offene Datei.</summary>
  TCopyLock = class(TInterfacedObject, IAtlasTwinCopyLock)
  private
    /// <summary>Offene Sperrdatei; nil nach Release.</summary>
    FStream: TStream;
  public
    /// <summary>Übernimmt die offene Sperrdatei AStream.</summary>
    constructor Create(AStream: TStream);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Release;
  end;

{ TCopyLock }

constructor TCopyLock.Create(AStream: TStream);
begin
  inherited Create;
  FStream := AStream;
end;

destructor TCopyLock.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TCopyLock.Release;
begin
  FreeAndNil(FStream);
end;

/// <summary>Sperrdatei der Kopie im Ordner ACopy.</summary>
function LockFileOf(const ACopy: string): string;
begin
  Result := ExcludeTrailingPathDelimiter(ACopy) + TAtlasTwinCopyLocks.cExtension;
end;

{ TAtlasTwinCopyLocks }

class function TAtlasTwinCopyLocks.Take(const ACopy: string; out ALock: IAtlasTwinCopyLock;
  out AError: string): TTextExclusiveOpen;
var
  mFile: string;
  mStream: TStream;
begin
  ALock := nil;
  mFile := LockFileOf(ACopy);
  ForceDirectories(ExtractFileDir(mFile));
  Result := TTextFiles.OpenExclusive(mFile, True, mStream, AError);
  if Result = TTextExclusiveOpen.Opened then
  begin
    ALock := TCopyLock.Create(mStream);
  end;
  if AError <> '' then
  begin
    AError := mFile + ': ' + AError;
  end;
end;

class procedure TAtlasTwinCopyLocks.Discard(const ACopy: string; const ALock: IAtlasTwinCopyLock);
begin
  ALock.Release;
  // Hat sie inzwischen ein anderer Lauf offen, bleibt sie stehen.
  TTextFiles.DeleteQuietly(LockFileOf(ACopy));
end;

end.
