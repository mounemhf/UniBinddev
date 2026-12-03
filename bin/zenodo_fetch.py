#!/usr/bin/env python3

# SPDX-FileCopyrightText: 2021-2026 University of Oslo
# SPDX-FileContributor: Paul Boddie <paul.boddie@ncmm.uio.no>
# SPDX-FileContributor: Mounem Houf <mounemhf10@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

"""
Obtain data from records stored by the Zenodo service.
"""

from getopt import getopt, GetoptError
from os import makedirs
from os.path import exists, getsize, join, split
from time import sleep
import hashlib, os, requests, sys


BASE_URL = "https://zenodo.org"
DEFAULT_CHUNK_SIZE = 64 * 1024
DEFAULT_DELAY_IN_SECONDS = 5
json_format = "application/json"


def download(url, pathname, chunk_size):
    """Download a URL to a local file using streamed chunks.

    Args:
        url: File download URL.
        pathname: Destination file path.
        chunk_size: Number of bytes read in each chunk.

    Returns:
        None.
    """

    with open(pathname, "wb") as f:
        with requests.get(url, stream=True) as r:
            for chunk in r.iter_content(chunk_size):
                f.write(chunk)


def GET(url, params=None, format=json_format):
    """Request a URL and return the response in the requested format.

    Args:
        url: Zenodo API URL.
        params: Optional dictionary of query parameters.
        format: Response media type.

    Returns:
        Parsed JSON content for JSON requests, otherwise response text.
    """

    headers = format and {"Accept" : format} or {}
    r = requests.get(url, params=params, headers=headers)
    if format == json_format:
        return r.json()
    else:
        return r.text


def download_files(files, output_dir, filenames=None,
                   chunk_size=DEFAULT_CHUNK_SIZE,
                   delay_in_seconds=DEFAULT_DELAY_IN_SECONDS):
    """Download missing or changed files and verify their integrity.

    Args:
        files: File metadata returned by get_file_descriptions.
        output_dir: Directory where downloaded files are stored.
        filenames: Optional list restricting which files are downloaded.
        chunk_size: Number of bytes read in each download chunk.
        delay_in_seconds: Delay between completed file downloads.

    Returns:
        True when all selected files are present and valid, otherwise False.
    """

    output_dir = output_dir or os.curdir
    filenames = filenames or []

    if not exists(output_dir):
        makedirs(output_dir)

    for file in files:
        checksum = file["checksum"]
        filename = file["filename"]
        size = file["size"]
        url = file["url"]

        if filenames and not filename in filenames:
            continue

        pathname = join(output_dir, filename)

        if not existing_download(pathname, checksum, size):
            print("Fetching %s..." % url, file=sys.stderr)
            download(url, pathname, chunk_size)

            if not existing_download(pathname, checksum, size):
                return False

            sleep(delay_in_seconds)

    return True


def existing_download(pathname, checksum, size):
    """Check an existing file against the expected MD5 checksum and size.

    Args:
        pathname: Local file path.
        checksum: Expected MD5 checksum.
        size: Expected file size in bytes.

    Returns:
        True if the file exists and both checks match, otherwise False.
    """

    return exists(pathname) and md5sum(pathname) == checksum and getsize(pathname) == size


def get_file_descriptions(response):
    """Extract file download metadata from a Zenodo record response.

    Args:
        response: Parsed JSON response from the Zenodo records API.

    Returns:
        A list of dictionaries containing checksum, filename, size and URL.
    """

    files = []

    for file in response["files"]:
        filename = file.get("filename") or file["key"]
        size = file["filesize"] if "filesize" in file else file["size"]
        url = file["links"].get("download") or file["links"]["self"]
        files.append({
            "checksum" : file["checksum"].split(":", 1)[-1],
            "filename" : filename,
            "size" : size,
            "url" : url,
            })

    return files


def show_files(files):
    """Print one filename per line.

    Args:
        files: File metadata returned by get_file_descriptions.

    Returns:
        None.
    """

    for file in files:
        print(file["filename"])


def md5sum(pathname):
    """Calculate the MD5 checksum of a file.

    Args:
        pathname: Local file path.

    Returns:
        The MD5 checksum as a hexadecimal string.
    """

    with open(pathname, "rb") as f:
        m = hashlib.md5(f.read())
        return m.hexdigest()


help_text = """\
Usage: %s <record identifier> [ -l | ( -f <filename> )... ] [ -o <output directory> ] [ -c <chunk size KiB> ] [ -d <delay seconds> ]

Download or show the contents of the Zenodo record having the given identifier.

If -l is specified, the contents will only be listed/shown.

If -f is specified with an accompanying filename, only the file with the given
name will be downloaded. More than one file can be specified by repeating the
option and providing another name.

If -o is specified, the files will be downloaded and placed in the indicated
directory.

The -c or --chunk-size option sets the download chunk size in KiB. The default
is 64 KiB. The value must be greater than zero.

The -d or --delay option sets the delay between file retrievals in seconds. The
default is 5 seconds. The value must be zero or greater.
"""


def main(args):
    """Parse command-line arguments and list or download a Zenodo record.

    Args:
        args: Command-line arguments, normally sys.argv.

    Returns:
        None.
    """

    progname = split(args[0])[-1]

    try:
        record_id = args[1]
    except IndexError:
        print(help_text % progname, file=sys.stderr)
        sys.exit(1)

    try:
        args, _ = getopt(args[2:], "f:lo:c:d:",
                         ["chunk-size=", "delay="])
    except GetoptError as exc:
        print("Invalid options: %s" % exc, file=sys.stderr)
        sys.exit(1)

    filenames = []
    output_dir = None
    show_only = False
    chunk_size = DEFAULT_CHUNK_SIZE
    delay_in_seconds = DEFAULT_DELAY_IN_SECONDS

    for arg, value in args:
        if arg == "-f":
            filenames.append(value)
        elif arg == "-l":
            show_only = True
        elif arg == "-o":
            output_dir = value
        elif arg in ("-c", "--chunk-size"):
            try:
                chunk_size = int(value) * 1024
                if chunk_size <= 0:
                    raise ValueError
            except ValueError:
                print("Chunk size must be a positive integer in KiB.", file=sys.stderr)
                sys.exit(1)
        elif arg in ("-d", "--delay"):
            try:
                delay_in_seconds = float(value)
                if delay_in_seconds < 0:
                    raise ValueError
            except ValueError:
                print("Delay must be a number greater than or equal to zero.", file=sys.stderr)
                sys.exit(1)

    response = GET("%s/api/records/%s" % (BASE_URL, record_id))
    files = get_file_descriptions(response)

    if show_only:
        show_files(files)
    elif not download_files(files, output_dir, filenames, chunk_size,
                            delay_in_seconds):
        print("Some files were not successfully downloaded.", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv)

# vim: tabstop=4 expandtab shiftwidth=4
