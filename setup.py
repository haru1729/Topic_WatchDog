# SPDX-FileCopyrightText: 2026 Haruto Handa
# SPDX-License-Identifier: BSD-3-Clause
from setuptools import find_packages, setup

package_name = 'topic_watchdog'

setup(
    name=package_name,
    version='0.0.0',
    packages=find_packages(exclude=['test']),
    data_files=[
        ('share/ament_index/resource_index/packages',
            ['resource/' + package_name]),
        ('share/' + package_name, ['package.xml']),
    ],
    install_requires=['setuptools'],
    zip_safe=True,
    maintainer='Haruto Handa',
    maintainer_email='harumaki.1729@gmail.com',
    description='Monitors the receive interval of the topics specified by parameters and reports delay and loss.',
    license='BSD-3-Clause',
    extras_require={
        'test': [
            'pytest',
        ],
    },
    entry_points={
        'console_scripts': [
            'watchdog_node = topic_watchdog.watchdog_node:main',
        ],
    },
)
